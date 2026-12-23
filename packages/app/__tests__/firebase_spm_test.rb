# frozen_string_literal: true

# rubocop:disable Metrics, Style/Documentation, Style/OneClassPerFile, Style/GlobalVars, Naming/MethodName
require 'minitest/autorun'
require 'json'
require 'tmpdir'
require 'fileutils'

# Mock Pod::Specification to capture dependency calls
class MockSpec
  attr_reader :dependencies, :name

  def initialize(name: 'RNFBApp')
    @dependencies = []
    @name = name
  end

  def dependency(name, version)
    @dependencies << { name: name, version: version }
  end
end

# Mocks for rnfirebase_add_spm_embed_phase's Xcodeproj-shaped installer walk.
# These stand in for real Xcodeproj::Project::Object::PBX* types so the
# embed-phase logic can be tested without CocoaPods/Xcodeproj installed.
class MockPhase
  attr_accessor :name, :shell_script, :shell_path, :always_out_of_date, :input_paths, :output_paths

  def initialize(name)
    @name = name
  end
end

class MockTarget
  attr_reader :shell_script_build_phases, :build_configurations, :dependencies
  attr_accessor :package_product_dependencies, :name

  def initialize(phase_names = [], package_product_dependencies: [], build_config_names: %w[Debug Release],
                 name: 'testing')
    @shell_script_build_phases = phase_names.map { |phase_name| MockPhase.new(phase_name) }
    @package_product_dependencies = package_product_dependencies
    @build_configurations = build_config_names.map { |config_name| MockBuildConfig.new(config_name) }
    @dependencies = []
    @name = name
  end

  # Mirrors `PBXNativeTarget#add_dependency` for the probe order aggregate.
  def add_dependency(other)
    @dependencies << MockTargetDependency.new(other, nil)
  end

  def new_shell_script_build_phase(name)
    phase = MockPhase.new(name)
    @shell_script_build_phases << phase
    phase
  end

  # Mirrors `AbstractTarget#build_settings(name)` → the named configuration's
  # `build_settings` hash. `rnfirebase_add_spm_core_to_app_target` uses this
  # API; `rnfirebase_apply_spm_build_settings` reads `config.build_settings`
  # directly — both must see the same mutable hash.
  def build_settings(config_name)
    config = @build_configurations.find { |c| c.name == config_name }
    config.build_settings
  end

  # Mirrors `PBXNativeTarget#frameworks_build_phase` (singular) → finds or
  # creates the target's one `PBXFrameworksBuildPhase`. Defaults to an empty
  # phase so every pre-existing test that never calls this keeps passing
  # unmodified -- this method, and the `files` collection it exposes, did not
  # exist on this mock before the fix for the missing `PBXBuildFile` link.
  def frameworks_build_phase
    @frameworks_build_phase ||= MockFrameworksBuildPhase.new
  end
end

# Mirrors `Xcodeproj::Project::Object::PBXFrameworksBuildPhase`'s
# `has_many :files, PBXBuildFile` -- the real collection
# `rnfirebase_add_spm_core_to_app_target` must append a `PBXBuildFile` to in
# order for Xcode to actually link a package product dependency, not just
# declare it (see `MockTarget#frameworks_build_phase` above).
class MockFrameworksBuildPhase
  attr_accessor :files

  def initialize
    @files = []
  end
end

class MockUserProject
  attr_reader :native_targets, :root_object
  attr_accessor :save_count

  def initialize(native_targets, package_references: [])
    @native_targets = native_targets
    @root_object = MockRootObject.new(package_references)
    @save_count = 0
  end

  # Stands in for `Xcodeproj::Project#new(klass)`, which allocates a
  # project-managed object of the given class.
  def new(klass)
    klass.new
  end

  def save
    @save_count += 1
  end
end

# Stands in for `Xcodeproj::Project::Object::PBXProject` (the real
# `Xcodeproj::Project#root_object`) -- specifically its `package_references`
# attribute (a `has_many :package_references, [XCRemoteSwiftPackageReference,
# XCLocalSwiftPackageReference]` collection), the only part of it
# rnfirebase_add_spm_core_to_app_target / rnfirebase_remove_spm_core_from_app_target
# read and mutate directly.
class MockRootObject
  attr_accessor :package_references

  def initialize(package_references = [])
    @package_references = package_references
  end
end

# Mocks for rnfirebase_add_spm_core_to_app_target /
# rnfirebase_remove_spm_core_from_app_target's use of
# Xcodeproj::Project::Object::XCRemoteSwiftPackageReference /
# XCSwiftPackageProductDependency. Defined under the real `Xcodeproj::Project::Object`
# namespace so production code's direct class references resolve to these
# lightweight stand-ins, instead of requiring the real (much heavier) `xcodeproj`
# gem. Local/Linux `yarn tests:ios:ruby` runs without installing xcodeproj;
# CI shape coverage lives on tests_e2e_ios.yml (debug + spm) after
# `BUNDLE_FROZEN=true bundle install` on the root Gemfile.
module Xcodeproj
  module Project
    module Object
      class XCRemoteSwiftPackageReference
        attr_accessor :repositoryURL, :requirement
        attr_reader :referrers

        def initialize
          @referrers = []
        end

        def add_referrer(referrer)
          @referrers << referrer
        end

        def remove_referrer(referrer)
          @referrers.delete(referrer)
        end

        def remove_from_project
          @referrers.clear
        end
      end

      class XCLocalSwiftPackageReference < XCRemoteSwiftPackageReference
        attr_accessor :relative_path
      end

      class XCSwiftPackageProductDependency
        attr_reader :package
        attr_accessor :product_name

        def package=(new_package)
          @package&.remove_referrer(self)
          @package = new_package
          new_package&.add_referrer(self)
        end

        def remove_from_project
          @package&.remove_referrer(self)
        end
      end

      # Mirrors `Xcodeproj::Project::Object::PBXBuildFile` -- specifically its
      # `has_one :product_ref, XCSwiftPackageProductDependency` attribute, the
      # real one `rnfirebase_add_spm_core_to_app_target` must set (not
      # `file_ref`, which is for plain file references) so a package product
      # dependency actually gets linked into the target's Frameworks build
      # phase, rather than merely declared on
      # `target.package_product_dependencies`. `file_ref` is modeled too, for
      # completeness, but unused by production code here.
      class PBXBuildFile
        attr_accessor :product_ref, :file_ref
      end

      class PBXTargetDependency
        attr_accessor :product_ref, :target, :name, :target_proxy
      end
    end
  end
end

# Stands in for `Xcodeproj::Project::Object::XCBuildConfiguration`, the real
# element type of `AbstractTarget#build_configurations`. Exposes both `name`
# (for `target.build_settings(config.name)`) and a mutable `build_settings`
# hash (for `rnfirebase_apply_spm_build_settings`, which reads
# `config.build_settings` directly).
# Target dependency that records either a same-project target or a package productRef.
class MockTargetDependency
  attr_accessor :target, :product_ref

  def initialize(target, product_ref)
    @target = target
    @product_ref = product_ref
  end
end

class MockBuildConfig
  attr_reader :name, :build_settings

  def initialize(name)
    @name = name
    @build_settings = {}
  end
end

# Stand-ins for `Pod::BuildType` and `Pod::Podfile::TargetDefinition`, just
# deep enough for `rnfirebase_fail_if_spm_static_linkage!` to read
# `target.target_definition.build_type.static?` -- the actual source of
# truth for the Podfile's `use_frameworks!(:linkage => ...)` choice.
#
# Deliberately *not* `AggregateTarget#build_as_static?` itself: real
# CocoaPods hardcodes every aggregate ("Pods-<target>") target's own
# `build_type` to `static_framework`/`static_library` regardless of
# `:linkage` (see `Installer::Analyzer#generate_aggregate_target`), so it's
# always `true` and can't distinguish the case this check cares about.
class MockBuildType
  attr_reader :kind

  def self.dynamic_framework
    new(kind: :dynamic_framework)
  end

  def self.static_framework
    new(kind: :static_framework)
  end

  def self.static_library
    new(kind: :static_library)
  end

  def initialize(static: false, kind: nil)
    @kind = kind || (static ? :static_framework : :dynamic_framework)
  end

  def static?
    %i[static_framework static_library].include?(@kind)
  end

  def ==(other)
    other.is_a?(MockBuildType) && other.kind == kind
  end
end

# `uses_frameworks: false` models a Podfile with no `use_frameworks!` at all:
# real CocoaPods then reports a `static_library` build type, which is also
# `static?`, so the check must name that case distinctly in its message.
class MockTargetDefinition
  attr_reader :build_type

  def initialize(static: false, uses_frameworks: true)
    @uses_frameworks = uses_frameworks
    @build_type = uses_frameworks ? MockBuildType.new(static: static) : MockBuildType.static_library
  end

  def uses_frameworks?
    @uses_frameworks
  end
end

# Stands in for `Pod::AggregateTarget` -- specifically its `user_project`
# (`Xcodeproj::Project`) and `target_definition`
# (`Pod::Podfile::TargetDefinition`) attributes, the two real properties
# every `rnfirebase_*` post-install helper in firebase_spm.rb actually reads
# off an `installer.aggregate_targets` entry. Deliberately does *not* model
# `Pod::Target#build_as_static?`/`#build_type` (the real aggregate target's
# own, always-static build type) -- see `MockBuildType`'s comment above for
# why that would model the wrong signal entirely for this check.
class MockAggregateTarget
  attr_reader :user_project, :name, :target_definition

  def initialize(user_project, name: 'Pods-testing', static_linkage: false, uses_frameworks: true)
    @user_project = user_project
    @name = name
    @target_definition = MockTargetDefinition.new(static: static_linkage, uses_frameworks: uses_frameworks)
  end
end

# Stands in for `Pod::Informative` (CocoaPods' user-facing error class) so
# `rnfirebase_fail_if_spm_static_linkage!` can be tested without the real
# `cocoapods-core` gem installed in this dependency-free Ruby unit-test job.
unless defined?(Pod::Informative)
  module Pod
    class Informative < StandardError
    end
  end
end

Pod.const_set(:BuildType, MockBuildType) unless defined?(Pod::BuildType)

class MockPodTarget
  attr_reader :name, :build_type

  def initialize(name, build_type:)
    @name = name
    @build_type = build_type
  end
end

# Stands in for `Pod::UI` (CocoaPods' user-facing output helper) so tests can
# assert on `Pod::UI.warn` calls -- e.g. from `rnfirebase_hook_cocoapods_post_install!`'s
# guard clauses -- without the real `cocoapods-core` gem installed in this
# dependency-free Ruby unit-test job. Collects everything printed so tests
# can assert on it; cleared in `setup` below since (like `Pod::Informative`
# above) it can't be "undefined" again once defined in this process.
unless defined?(Pod::UI)
  module Pod
    module UI
      class << self
        attr_accessor :warnings, :messages
      end

      def self.warn(message)
        (self.warnings ||= []) << message
      end

      def self.puts(message)
        (self.messages ||= []) << message
      end
    end
  end
end

# `colored2` (a real CocoaPods dependency) patches `String#yellow` etc.,
# used by a couple of existing `Pod::UI.puts "...".yellow + ...` call sites
# in firebase_spm.rb. Stubbed as a no-op here so those call sites don't
# raise `NoMethodError` now that `defined?(Pod::UI)` is true above.
unless String.method_defined?(:yellow)
  class String
    def yellow
      self
    end
  end
end

# Stands in for `Pod::Installer` -- specifically its `aggregate_targets`
# attribute (a plain `attr_reader`), the only part of the real installer
# every `rnfirebase_*` post-install helper in firebase_spm.rb actually reads.
# Optional `pods_project` covers `rnfirebase_ensure_pods_uuid_counter_safe!`
# / `rnfirebase_verify_pods_project_uuid_integrity!`.
# `rnfirebase_hook_cocoapods_post_install!` itself is tested separately,
# against a fake class shaped like `Pod::Installer` (see
# `new_fake_cocoapods_installer_class` below), since there's no real
# `Pod::Installer` to alias/wrap without a full CocoaPods environment.
class MockInstaller
  attr_reader :aggregate_targets, :pods_project, :pod_targets, :podfile

  def initialize(aggregate_targets, pods_project: nil, pod_targets: [], podfile: nil)
    @aggregate_targets = aggregate_targets
    @pods_project = pods_project
    @pod_targets = pod_targets
    @podfile = podfile
  end
end

# Stands in for `Pod::Project` (CocoaPods' Xcodeproj subclass) -- specifically
# `@uuid_prefix`, `@generated_uuids`, `@available_uuids`, `objects_by_uuid`,
# and `root_object`, the surfaces
# `rnfirebase_ensure_pods_uuid_counter_safe!` /
# `rnfirebase_verify_pods_project_uuid_integrity!` read and mutate.
class MockPodsProject
  attr_reader :objects_by_uuid, :targets
  attr_accessor :root_object, :save_count

  def initialize(uuid_prefix:, objects_by_uuid: {}, generated_uuids: [], available_uuids: [], root_object: nil,
                 targets: [])
    @uuid_prefix = uuid_prefix
    @objects_by_uuid = objects_by_uuid
    @generated_uuids = generated_uuids
    @available_uuids = available_uuids
    @root_object = root_object
    @targets = targets
    @save_count = 0
  end

  def save
    @save_count += 1
  end

  def new(klass)
    klass.new
  end

  def new_aggregate_target(name)
    target = MockTarget.new([], name: name)
    @targets << target
    target
  end
end

# Stands in for an `Xcodeproj::Project::Object` entry in `objects_by_uuid` --
# only `uuid` + `isa` are needed for the Pods UUID integrity check.
class MockProjectObject
  attr_reader :uuid, :isa

  def initialize(uuid, isa:)
    @uuid = uuid
    @isa = isa
  end
end

class FirebaseSpmTest < Minitest::Test
  def setup
    # Remove spm_dependency if defined from a previous test
    if defined?(spm_dependency)
      Object.send(:remove_method, :spm_dependency)
    end
    # NOTE: a Ruby global variable can't be "undefined" again once assigned in this
    # process, so `defined?($RNFirebaseDisableSPM)` stays true for the rest of the
    # suite after the first test that touches it. Resetting the value to nil (rather
    # than relying on `defined?` alone) is exactly the behavior rnfirebase_spm_disabled?
    # is meant to guard against, so tests below assert on it explicitly.
    $RNFirebaseDisableSPM = nil
    ENV.delete('RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE')
    # `RNFirebaseSPM` gives us a real, deliberate reset primitive for the SPM
    # active/version/url state instead of relying on that same one-way-`defined?`
    # workaround -- unlike a bare global, `reset!` can put it back to a genuinely
    # "never activated" state between tests, not just back to a falsy value.
    # Guarded with `defined?` because the very first test's `setup` runs before
    # any test has `load`ed firebase_spm.rb yet, so the constant doesn't exist.
    RNFirebaseSPM.reset! if defined?(RNFirebaseSPM)
    @expo_created_by_test = false
    Expo.send(:remove_const, :PrecompiledModules) if defined?(Expo::PrecompiledModules)
    # Outer Expo constant removal is ownership-gated: see teardown.
    # Reset the `Pod::UI` mock's captured output between tests.
    Pod::UI.warnings = []
    Pod::UI.messages = []
  end

  def load_firebase_spm
    # Force re-evaluation of the file
    load File.join(__dir__, '..', 'firebase_spm.rb')
  end

  # Removes the outer `Expo` constant only when this test instance created it
  # (tracked via @expo_created_by_test) and it is still an empty module. A
  # pre-existing Expo constant that existed before the test ran is preserved.
  # Direct testing of teardown mechanics is impractical without calling teardown
  # manually or examining cross-instance state; the Expo restore tests exercise
  # the full create-use-clean path through the normal Minitest lifecycle.
  def teardown
    Expo.send(:remove_const, :PrecompiledModules) if defined?(Expo::PrecompiledModules)
    return unless @expo_created_by_test

    Object.send(:remove_const, :Expo) if defined?(Expo) && Expo.is_a?(Module) && Expo.constants.empty?
  end

  # Creates the outer `Expo` module if not already defined, marking this test
  # instance as the owner so teardown can remove it. Both
  # `stub_expo_precompiled_modules` and any test that manually constructs a
  # partial `Expo::PrecompiledModules` must go through this helper.
  def ensure_expo_module!
    return if defined?(Expo)

    Object.const_set(:Expo, Module.new)
    @expo_created_by_test = true
  end

  def stub_expo_precompiled_modules(enabled:, linkage:)
    ensure_expo_module!
    precompiled_modules = Module.new
    precompiled_modules.define_singleton_method(:enabled?) { enabled }
    precompiled_modules.define_singleton_method(:linkage) { |_| linkage }
    Expo.const_set(:PrecompiledModules, precompiled_modules)
  end

  # ── Missing spm_dependency fails loud (CocoaPods Firebase path removed) ──

  def test_missing_spm_single_product_fails_loud
    load_firebase_spm

    spec = MockSpec.new
    error = assert_raises(Pod::Informative) do
      firebase_dependency(spec, '13.0.0', ['FirebaseAuth'], 'Firebase/Auth')
    end

    assert_empty spec.dependencies
    assert_includes error.message, 'spm_dependency'
  end

  def test_missing_spm_multiple_products_fails_loud
    load_firebase_spm

    spec = MockSpec.new
    error = assert_raises(Pod::Informative) do
      firebase_dependency(spec, '13.0.0',
                          ['FirebaseCrashlytics'],
                          ['Firebase/Crashlytics', 'FirebaseCoreExtension'])
    end

    assert_empty spec.dependencies
    assert_includes error.message, 'no longer distributed through CocoaPods'
  end

  # ── SPM path (spm_dependency IS defined) ──

  def test_spm_single_product
    # Define spm_dependency mock to capture the call
    spm_calls = []
    Object.define_method(:spm_dependency) do |spec, **kwargs|
      spm_calls << { spec: spec, **kwargs }
    end

    load_firebase_spm

    spec = MockSpec.new
    firebase_dependency(spec, '12.10.0', ['FirebaseAuth'], 'Firebase/Auth')

    # CocoaPods dependency should NOT be called
    assert_equal 0, spec.dependencies.length

    # SPM dependency should be called with correct params
    assert_equal 1, spm_calls.length
    call = spm_calls[0]
    assert_equal spec, call[:spec]
    assert_equal 'https://github.com/firebase/firebase-ios-sdk.git', call[:url]
    assert_equal({ kind: 'exactVersion', version: '12.10.0' }, call[:requirement])
    assert_equal ['FirebaseAuth'], call[:products]
  end

  def test_spm_multiple_products_ignores_cocoapods_extras
    spm_calls = []
    Object.define_method(:spm_dependency) do |spec, **kwargs|
      spm_calls << { spec: spec, **kwargs }
    end

    load_firebase_spm

    spec = MockSpec.new
    # Crashlytics: SPM only needs FirebaseCrashlytics, CocoaPods needs 2 pods
    firebase_dependency(spec, '12.10.0',
                        ['FirebaseCrashlytics'],
                        ['Firebase/Crashlytics', 'FirebaseCoreExtension'])

    # CocoaPods not called
    assert_equal 0, spec.dependencies.length

    # SPM called with only the SPM products (no FirebaseCoreExtension)
    assert_equal 1, spm_calls.length
    assert_equal ['FirebaseCrashlytics'], spm_calls[0][:products]
  end

  def test_probe_dynamic_firebase_leaves_local_umbrella_owned_by_app_target
    spm_calls = []
    Object.define_method(:spm_dependency) do |spec, **kwargs|
      spm_calls << { spec: spec, **kwargs }
    end

    ENV['RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE'] = '1'
    load_firebase_spm

    spec = MockSpec.new
    firebase_dependency(spec, '12.10.0', %w[FirebaseCore FirebaseInstallations], 'Firebase/CoreOnly')

    assert_empty spec.dependencies
    assert RNFirebaseSPM.active?
    assert RNFirebaseSPM.umbrella?
    assert_empty spm_calls,
                 'RNFBApp must not get a direct package-product dependency; ' \
                 'it exposes transitive Firebase headers to Objective-C++'
  end

  def test_probe_dynamic_firebase_flag_off_keeps_remote_products
    spm_calls = []
    Object.define_method(:spm_dependency) do |spec, **kwargs|
      spm_calls << { spec: spec, **kwargs }
    end

    ENV['RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE'] = '0'
    load_firebase_spm

    spec = MockSpec.new
    firebase_dependency(spec, '12.10.0', %w[FirebaseCore FirebaseInstallations], 'Firebase/CoreOnly')

    assert_equal 1, spm_calls.length
    assert_equal RNFirebaseSPM.url, spm_calls[0][:url]
    assert_equal %w[FirebaseCore FirebaseInstallations], spm_calls[0][:products]
    refute RNFirebaseSPM.umbrella?
  end

  def test_add_core_links_local_umbrella_when_probe_active
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :umbrella)

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_add_spm_core_to_app_target(installer)

    assert_equal 1, target.package_product_dependencies.length
    ref = target.package_product_dependencies[0]
    assert_equal RNFIREBASE_SPM_UMBRELLA_PRODUCT, ref.product_name
    assert_equal RNFirebaseSPM.umbrella_path, ref.package.relative_path
    assert_equal 1, target.frameworks_build_phase.files.length
    assert_equal 1, user_project.save_count
  end

  def test_probe_graph_keeps_umbrella_product_on_app_and_injects_only_artifact_paths_into_pod
    spm_calls = []
    Object.define_method(:spm_dependency) do |spec, **kwargs|
      spm_calls << { spec: spec, **kwargs }
    end
    ENV['RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE'] = '1'
    load_firebase_spm
    firebase_dependency(
      MockSpec.new,
      '12.10.0',
      %w[FirebaseCore FirebaseInstallations],
      'Firebase/CoreOnly'
    )

    app_target = MockTarget.new(['[CP] Embed Pods Frameworks'], name: 'testing')
    user_project = MockUserProject.new([app_target])
    rnfb_app_pod = MockTarget.new([], name: 'RNFBApp')
    pods_project = MockPodsProject.new(uuid_prefix: 'ABCDEF', targets: [rnfb_app_pod])
    pods_project.root_object = MockRootObject.new
    installer = MockInstaller.new(
      [MockAggregateTarget.new(user_project)],
      pods_project: pods_project
    )

    rnfirebase_add_spm_core_to_app_target(installer)
    rnfirebase_apply_spm_build_settings(installer)

    assert_empty spm_calls, 'firebase_dependency must not attach RNFBFirebase to the pod'
    assert_equal [RNFIREBASE_SPM_UMBRELLA_PRODUCT],
                 app_target.package_product_dependencies.map(&:product_name)
    assert_empty rnfb_app_pod.package_product_dependencies
    app_ref = app_target.package_product_dependencies.fetch(0)
    assert_same app_ref, app_target.frameworks_build_phase.files.fetch(0).product_ref

    rnfb_app_pod.build_configurations.each do |config|
      settings = config.build_settings
      assert_equal [
        '$(inherited)',
        '${BUILD_DIR}/${CONFIGURATION}${EFFECTIVE_PLATFORM_NAME}',
        '${BUILD_DIR}/${CONFIGURATION}${EFFECTIVE_PLATFORM_NAME}/RNFBFirebase.swiftmodule'
      ], rnfirebase_build_setting_list(settings['SWIFT_INCLUDE_PATHS'])
      assert_equal [
        '$(inherited)',
        '${BUILD_DIR}/${CONFIGURATION}${EFFECTIVE_PLATFORM_NAME}/PackageFrameworks'
      ], rnfirebase_build_setting_list(settings['FRAMEWORK_SEARCH_PATHS'])
      assert_equal [
        '$(inherited)',
        '-ObjC',
        '-framework',
        RNFIREBASE_SPM_UMBRELLA_PRODUCT
      ], rnfirebase_build_setting_list(settings['OTHER_LDFLAGS'])
    end
    order_target = pods_project.targets.find { |candidate| candidate.name == RNFIREBASE_SPM_PROBE_ORDER_TARGET }
    refute_nil order_target
    assert_empty order_target.package_product_dependencies
    assert_equal(
      [RNFIREBASE_SPM_UMBRELLA_PRODUCT],
      order_target.dependencies.map { |dep| dep.product_ref.product_name }
    )
    assert_equal [order_target], rnfb_app_pod.dependencies.map(&:target)
    assert_empty(rnfb_app_pod.dependencies.select(&:product_ref))
  end

  # ── $RNFirebaseDisableSPM semantics (must check truthiness, not defined?) ──

  def test_disable_spm_true_fails_loud_without_cocoapods_pods
    Object.define_method(:spm_dependency) { |*| raise 'spm_dependency should not be called' }

    load_firebase_spm
    $RNFirebaseDisableSPM = true

    spec = MockSpec.new
    error = assert_raises(Pod::Informative) do
      firebase_dependency(spec, '13.0.0', ['FirebaseAuth'], 'Firebase/Auth')
    end

    assert_empty spec.dependencies
    assert_includes error.message, 'no longer distributed through CocoaPods'
    assert_includes error.message, '$RNFirebaseDisableSPM = true'
    assert_includes error.message, 'use_frameworks! :linkage => :dynamic'
  end

  def test_disable_spm_false_still_uses_spm
    spm_calls = []
    Object.define_method(:spm_dependency) do |spec, **kwargs|
      spm_calls << { spec: spec, **kwargs }
    end

    load_firebase_spm
    # Config generators / Expo plugins / env-templated Podfiles may emit `false`
    # rather than omitting the assignment entirely. This must NOT disable SPM.
    $RNFirebaseDisableSPM = false

    spec = MockSpec.new
    firebase_dependency(spec, '12.10.0', ['FirebaseAuth'], 'Firebase/Auth')

    assert_equal 0, spec.dependencies.length
    assert_equal 1, spm_calls.length
    assert_equal ['FirebaseAuth'], spm_calls[0][:products]
  end

  def test_disable_spm_unset_uses_spm
    spm_calls = []
    Object.define_method(:spm_dependency) do |spec, **kwargs|
      spm_calls << { spec: spec, **kwargs }
    end

    load_firebase_spm

    spec = MockSpec.new
    firebase_dependency(spec, '12.10.0', ['FirebaseAuth'], 'Firebase/Auth')

    assert_equal 0, spec.dependencies.length
    assert_equal 1, spm_calls.length
  end

  # ── RNFBApp second GoogleUtilities declarer ──

  def with_rnfb_layout(*siblings)
    Dir.mktmpdir do |root|
      app_dir = File.join(root, 'app')
      FileUtils.mkdir_p(app_dir)
      siblings.each do |name|
        FileUtils.mkdir_p(File.join(root, name))
        File.write(File.join(root, name, 'package.json'), '{}')
      end
      yield app_dir
    end
  end

  def spm_dep_pin(name)
    JSON.parse(File.read(File.join(__dir__, '..', 'package.json'))).dig('sdkVersions', 'ios', 'spmDeps', name)
  end

  def capture_spm_calls
    calls = []
    Object.define_method(:spm_dependency) { |spec, **kwargs| calls << { spec: spec, **kwargs } }
    calls
  end

  def test_gul_sibling_detection_matches_app_delegate_swizzler_users_only
    load_firebase_spm

    with_rnfb_layout { |app_dir| refute rnfirebase_gul_sharing_sibling_installed?(app_dir) }
    with_rnfb_layout('app-check', 'firestore') { |app_dir| refute rnfirebase_gul_sharing_sibling_installed?(app_dir) }
    with_rnfb_layout('messaging') { |app_dir| assert rnfirebase_gul_sharing_sibling_installed?(app_dir) }
    with_rnfb_layout('analytics') { |app_dir| assert rnfirebase_gul_sharing_sibling_installed?(app_dir) }
    with_rnfb_layout('auth') { |app_dir| assert rnfirebase_gul_sharing_sibling_installed?(app_dir) }
    with_rnfb_layout('app-distribution') { |app_dir| assert rnfirebase_gul_sharing_sibling_installed?(app_dir) }
  end

  def test_gul_sibling_detection_ignores_directory_without_package_json
    load_firebase_spm

    with_rnfb_layout do |app_dir|
      FileUtils.mkdir_p(File.join(app_dir, '..', 'messaging'))
      refute rnfirebase_gul_sharing_sibling_installed?(app_dir)
    end
  end

  def test_declares_shared_google_utilities_when_sibling_installed_and_spm_active
    calls = capture_spm_calls
    load_firebase_spm
    spec = MockSpec.new

    with_rnfb_layout('messaging', 'analytics') do |app_dir|
      assert rnfirebase_declare_shared_google_utilities(spec, app_dir)
    end

    assert_equal 1, calls.length
    assert_same spec, calls[0][:spec]
    assert_equal 'https://github.com/google/GoogleUtilities.git', calls[0][:url]
    expected = { kind: 'upToNextMajorVersion', minimumVersion: spm_dep_pin('googleUtilities') }
    assert_equal expected, calls[0][:requirement]
    assert_equal %w[GULNetwork GULReachability GULMethodSwizzler GULAppDelegateSwizzler], calls[0][:products]
  end

  # #9537: auth without messaging/analytics (the app-check,auth,firestore graph).
  def test_declares_shared_google_utilities_with_only_auth_installed
    calls = capture_spm_calls
    load_firebase_spm
    spec = MockSpec.new

    with_rnfb_layout('app-check', 'auth', 'firestore') do |app_dir|
      assert rnfirebase_declare_shared_google_utilities(spec, app_dir)
    end

    assert_equal 1, calls.length
    assert_same spec, calls[0][:spec]
    assert_equal rnfirebase_google_utilities_spm[:url], calls[0][:url]
    assert_equal %w[GULNetwork GULReachability GULMethodSwizzler GULAppDelegateSwizzler], calls[0][:products]
  end

  # #9537 review: FirebaseAppDistribution also uses GULAppDelegateSwizzler.
  def test_declares_shared_google_utilities_with_only_app_distribution_installed
    calls = capture_spm_calls
    load_firebase_spm
    spec = MockSpec.new

    with_rnfb_layout('app-distribution') do |app_dir|
      assert rnfirebase_declare_shared_google_utilities(spec, app_dir)
    end

    assert_equal 1, calls.length
    assert_same spec, calls[0][:spec]
    assert_equal rnfirebase_google_utilities_spm[:url], calls[0][:url]
    assert_equal %w[GULNetwork GULReachability GULMethodSwizzler GULAppDelegateSwizzler], calls[0][:products]
  end

  def test_skips_shared_google_utilities_without_sibling
    calls = capture_spm_calls
    load_firebase_spm

    with_rnfb_layout('app-check', 'firestore') do |app_dir|
      refute rnfirebase_declare_shared_google_utilities(MockSpec.new, app_dir)
    end

    assert_empty calls
  end

  def test_skips_shared_google_utilities_when_spm_disabled
    calls = capture_spm_calls
    load_firebase_spm
    $RNFirebaseDisableSPM = true

    with_rnfb_layout('messaging') do |app_dir|
      refute rnfirebase_declare_shared_google_utilities(MockSpec.new, app_dir)
    end

    assert_empty calls
  end

  def test_skips_shared_google_utilities_without_spm_dependency
    load_firebase_spm

    with_rnfb_layout('analytics') do |app_dir|
      refute rnfirebase_declare_shared_google_utilities(MockSpec.new, app_dir)
    end
  end

  def test_messaging_and_analytics_podspecs_use_shared_google_utilities_spec
    %w[messaging/RNFBMessaging analytics/RNFBAnalytics].each do |podspec|
      source = File.read(File.join(__dir__, '..', '..', "#{podspec}.podspec"))
      assert_includes source, 'spm_dependency(s, **rnfirebase_google_utilities_spm)'
      refute_includes source, 'GoogleUtilities.git', "#{podspec}.podspec declares GoogleUtilities inline"
    end
  end

  def test_rnfbapp_podspec_calls_shared_google_utilities_declarer
    source = File.read(File.join(__dir__, '..', 'RNFBApp.podspec'))

    assert_includes source, 'rnfirebase_declare_shared_google_utilities(s, __dir__)'
  end

  # ── AppCheckCore declarers (RNFBAppCheck + RNFBApp) ──

  def test_declares_app_check_core_when_spm_active
    calls = capture_spm_calls
    load_firebase_spm
    spec = MockSpec.new(name: 'RNFBAppCheck')

    assert rnfirebase_declare_app_check_core(spec)

    assert_equal 1, calls.length
    assert_same spec, calls[0][:spec]
    assert_equal 'https://github.com/google/app-check.git', calls[0][:url]
    assert_equal({ kind: 'upToNextMajorVersion', minimumVersion: spm_dep_pin('appCheck') }, calls[0][:requirement])
    assert_equal %w[AppCheckCore AppCheckRecaptchaProvider], calls[0][:products]
  end

  def test_skips_app_check_core_when_spm_disabled
    calls = capture_spm_calls
    load_firebase_spm
    $RNFirebaseDisableSPM = true

    refute rnfirebase_declare_app_check_core(MockSpec.new)
    assert_empty calls
  end

  def test_skips_app_check_core_without_spm_dependency
    load_firebase_spm

    refute rnfirebase_declare_app_check_core(MockSpec.new)
  end

  def test_rnfbapp_declares_app_check_core_only_with_app_check_installed
    calls = capture_spm_calls
    load_firebase_spm

    with_rnfb_layout('messaging', 'auth') do |app_dir|
      refute rnfirebase_declare_shared_app_check_core(MockSpec.new, app_dir)
    end
    with_rnfb_layout do |app_dir|
      FileUtils.mkdir_p(File.join(app_dir, '..', 'app-check'))
      refute rnfirebase_declare_shared_app_check_core(MockSpec.new, app_dir)
    end
    assert_empty calls

    with_rnfb_layout('app-check') do |app_dir|
      assert rnfirebase_declare_shared_app_check_core(MockSpec.new, app_dir)
    end
    assert_equal 1, calls.length
    assert_equal %w[AppCheckCore AppCheckRecaptchaProvider], calls[0][:products]
  end

  def test_rnfbapp_skips_app_check_core_when_spm_disabled
    calls = capture_spm_calls
    load_firebase_spm
    $RNFirebaseDisableSPM = true

    with_rnfb_layout('app-check') do |app_dir|
      refute rnfirebase_declare_shared_app_check_core(MockSpec.new, app_dir)
    end
    assert_empty calls
  end

  def test_podspecs_call_app_check_core_declarers
    app = File.read(File.join(__dir__, '..', 'RNFBApp.podspec'))
    app_check = File.read(File.join(__dir__, '..', '..', 'app-check', 'RNFBAppCheck.podspec'))

    assert_includes app, 'rnfirebase_declare_shared_app_check_core(s, __dir__)'
    assert_includes app_check, 'rnfirebase_declare_app_check_core(s)'
  end

  # ── FirebaseCore declared by pods that call FirebaseCore classes ──
  #
  # When another pod declares the same Firebase product, Xcode links the pod
  # against one shared package framework that does not re-export FirebaseCore,
  # so a class message like `[FIRApp allApps]` fails to link unless the pod
  # declares FirebaseCore itself.

  FIREBASE_CORE_CLASS_MESSAGE = /
    \[\s*(?:FIRApp|FIRConfiguration|FIROptions)\s+[A-Za-z]   # [FIRApp allApps]
    | \b(?:FIRApp|FIRConfiguration|FIROptions)\s*\.\s*[a-z]  # FIRApp.defaultApp
  /x
  FIREBASE_CORE_SWIFT_CALL = /\b(?:FirebaseApp|FirebaseConfiguration|FirebaseOptions)\s*\.\s*[a-z]/

  # Comments and #import lines mention FIRApp without calling it
  # (e.g. `#import "RNFBApp/RCTConvert+FIRApp.h"`, `// FIRApp.name ...`).
  # String literals are blanked first so `@"image/*"` or a URL cannot start a comment.
  def native_code_only(source)
    source.gsub(/^\s*#\s*(?:import|include)\b[^\n]*/, '')
          .gsub(/@?"(?:\\.|[^"\\\n])*"/, '""')
          .gsub(%r{/\*.*?\*/}m, '')
          .gsub(%r{//[^\n]*}, '')
  end

  def firebase_dependency_products(podspec_source)
    match = podspec_source.match(/firebase_dependency\(\s*s,\s*firebase_sdk_version,\s*\[([^\]]*)\]/m)
    return [] unless match

    match[1].scan(/'([^']+)'/).flatten
  end

  def pods_calling_firebase_core_classes
    packages_dir = File.expand_path(File.join(__dir__, '..', '..'))
    Dir.glob(File.join(packages_dir, '*', 'ios', '**', '*.{m,mm,swift}')).filter_map do |path|
      relative = path.delete_prefix("#{packages_dir}/")
      next if relative.start_with?('app/') || relative.include?('UnitTests/')

      pattern = path.end_with?('.swift') ? FIREBASE_CORE_SWIFT_CALL : FIREBASE_CORE_CLASS_MESSAGE
      next unless native_code_only(File.read(path)).match?(pattern)

      relative.split('/').first
    end.uniq.sort
  end

  def test_firebase_core_scan_ignores_comments_and_imports_but_sees_dot_syntax
    ignored = <<~OBJC
      #import "RNFBApp/RCTConvert+FIRApp.h"
      // FIRApp.name is the native app name; [FIRApp allApps] is not called here
      /* [FIRConfiguration sharedInstance] */
    OBJC
    called = "#{ignored}NSString *name = FIRApp.defaultApp.name;\n"
    after_string = <<~OBJC
      NSString *mime = @"image/*";
      NSDictionary *apps = [FIRApp allApps];
      NSString *url = @"http://x"; /* note */
    OBJC

    refute_match FIREBASE_CORE_CLASS_MESSAGE, native_code_only(ignored)
    assert_match FIREBASE_CORE_CLASS_MESSAGE, native_code_only(called)
    assert_match FIREBASE_CORE_CLASS_MESSAGE, native_code_only(after_string)
  end

  def test_pods_calling_firebase_core_classes_declare_firebase_core
    callers = pods_calling_firebase_core_classes

    assert_includes callers, 'auth', 'class-message scan found no known caller'

    callers.each do |package|
      podspec = Dir.glob(File.join(__dir__, '..', '..', package, 'RNFB*.podspec')).first
      refute_nil podspec, "#{package} calls FirebaseCore classes but has no RNFB*.podspec"
      products = firebase_dependency_products(File.read(podspec))

      assert_includes products, 'FirebaseCore', "#{File.basename(podspec)} calls FirebaseCore classes"
    end
  end

  def test_shared_google_utilities_declares_app_delegate_swizzler_for_messaging
    load_firebase_spm
    messaging_sources = Dir.glob(File.join(__dir__, '..', '..', 'messaging', 'ios', 'RNFBMessaging', '*.{m,mm}'))

    assert(messaging_sources.any? { |path| File.read(path).match?(/\[\s*GULAppDelegateSwizzler\s+[A-Za-z]/) })
    assert_includes rnfirebase_google_utilities_spm[:products], 'GULAppDelegateSwizzler'
  end

  # ── URL from package.json ──

  def test_reads_spm_url_from_package_json
    load_firebase_spm

    assert_equal 'https://github.com/firebase/firebase-ios-sdk.git', RNFirebaseSPM.url
  end

  def test_reads_spm_dep_minimums_from_package_json
    load_firebase_spm

    %w[appCheck googleUtilities].each do |name|
      assert_match(/\A\d+\.\d+\.\d+\z/, spm_dep_pin(name))
      assert_equal spm_dep_pin(name), RNFirebaseSPM.dep_minimum(name)
    end
  end

  def test_dep_minimum_raises_when_spm_dep_missing
    load_firebase_spm
    RNFirebaseSPM.instance_variable_set(:@ios_sdk_versions, { 'spmDeps' => { 'appCheck' => ' ' } })

    %w[appCheck googleUtilities].each do |name|
      error = assert_raises(Pod::Informative) { RNFirebaseSPM.dep_minimum(name) }
      assert_includes error.message, "sdkVersions.ios.spmDeps.#{name}"
    end
  ensure
    RNFirebaseSPM.instance_variable_set(:@ios_sdk_versions, nil)
  end

  def test_local_umbrella_package_exact_version_matches_package_json_sdk_pin
    app_package = JSON.parse(File.read(File.join(__dir__, '..', 'package.json')))
    expected_version = app_package.dig('sdkVersions', 'ios', 'firebase')
    manifest = File.read(File.join(__dir__, '..', 'ios', 'RNFBFirebase', 'Package.swift'))
    exact_versions = manifest.scan(/exact:\s*"([^"]+)"/).flatten

    assert_equal [expected_version], exact_versions
  end

  # ── RNFirebaseSPM.active? tracking (replaces reflecting into RN's `SPM`
  #    internal object, which rnfirebase_add_spm_embed_phase used to do) ──

  def test_spm_path_sets_active_flag
    Object.define_method(:spm_dependency) { |*| nil }
    load_firebase_spm

    refute RNFirebaseSPM.active?
    firebase_dependency(MockSpec.new, '12.10.0', ['FirebaseAuth'], 'Firebase/Auth')
    assert RNFirebaseSPM.active?
  end

  def test_missing_spm_dependency_fails_loud_without_cocoapods_pods
    load_firebase_spm

    spec = MockSpec.new
    error = assert_raises(Pod::Informative) do
      firebase_dependency(spec, '13.0.0', ['FirebaseAuth'], 'Firebase/Auth')
    end

    assert_empty spec.dependencies
    refute RNFirebaseSPM.active?
    assert_includes error.message, 'no longer distributed through CocoaPods'
    assert_includes error.message, 'spm_dependency'
  end

  def test_disabled_spm_fails_loud_even_if_spm_dependency_defined
    Object.define_method(:spm_dependency) { |*| raise 'spm_dependency should not be called' }
    load_firebase_spm
    $RNFirebaseDisableSPM = true

    error = assert_raises(Pod::Informative) do
      firebase_dependency(MockSpec.new, '13.0.0', ['FirebaseAuth'], 'Firebase/Auth')
    end

    refute RNFirebaseSPM.active?
    assert_includes error.message, '$RNFirebaseDisableSPM = true'
  end

  def test_active_raises_when_flag_set_without_version
    load_firebase_spm
    RNFirebaseSPM.instance_variable_set(:@active, true)
    RNFirebaseSPM.instance_variable_set(:@version, nil)

    error = assert_raises(Pod::Informative) { RNFirebaseSPM.active? }
    assert_includes error.message, 'marked active without a recorded version'
  end

  def test_active_raises_when_flag_set_with_empty_version
    load_firebase_spm
    RNFirebaseSPM.instance_variable_set(:@active, true)
    RNFirebaseSPM.instance_variable_set(:@version, '   ')

    error = assert_raises(Pod::Informative) { RNFirebaseSPM.active? }
    assert_includes error.message, 'marked active without a recorded version'
  end

  # ── rnfirebase_build_setting_list ──

  def test_build_setting_list_dups_non_empty_array
    load_firebase_spm

    original = ['$(inherited)', '-ObjC']
    result = rnfirebase_build_setting_list(original)

    assert_equal original, result
    refute_same original, result
  end

  def test_build_setting_list_defaults_nil_empty_string_and_empty_array
    load_firebase_spm

    assert_equal ['$(inherited)'], rnfirebase_build_setting_list(nil)
    assert_equal ['$(inherited)'], rnfirebase_build_setting_list('')
    assert_equal ['$(inherited)'], rnfirebase_build_setting_list([])
  end

  def test_build_setting_list_splits_whitespace_string
    load_firebase_spm

    assert_equal %w[$(inherited) -ObjC], rnfirebase_build_setting_list('$(inherited) -ObjC')
  end

  # ── rnfirebase_add_spm_embed_phase (invoked automatically by
  #    rnfirebase_hook_cocoapods_post_install!, tested separately below) ──

  def test_embed_phase_noop_when_spm_not_active
    load_firebase_spm

    installer = MockInstaller.new(nil) # would raise if ever touched
    rnfirebase_add_spm_embed_phase(installer)
    # No error raised => returned early without walking `installer.aggregate_targets`.
  end

  def test_embed_phase_noop_without_cp_embed_pods_frameworks_phase
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new(['[CP] Some Other Phase'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_add_spm_embed_phase(installer)

    # Unchanged: still only the pre-existing unrelated phase, no RNFB phase added.
    assert_equal 1, target.shell_script_build_phases.length
    assert_equal '[CP] Some Other Phase', target.shell_script_build_phases[0].name
    assert_equal 0, user_project.save_count
  end

  def test_embed_phase_adds_phase_when_active_and_cp_phase_present
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_add_spm_embed_phase(installer)

    rnfb_phase = target.shell_script_build_phases.find { |p| p.name == RNFIREBASE_SPM_EMBED_PHASE_NAME }
    refute_nil rnfb_phase
    assert_equal '/bin/bash', rnfb_phase.shell_path
    assert_equal '1', rnfb_phase.always_out_of_date
    assert_includes rnfb_phase.shell_script, 'PackageFrameworks'
    # Regression net for #9154 / SAE-1: the embed script must filter out
    # static (ar archive) frameworks before rsync, via `file -b` and
    # "dynamically linked". Fast, dependency-free guard against a future
    # refactor stripping the filter from the generated phase text.
    assert_includes rnfb_phase.shell_script, 'dynamically linked'
    assert_includes rnfb_phase.shell_script, 'file -b'
    assert_includes rnfb_phase.shell_script,
                    'Skipping ${framework_name}: binary missing or not dynamically linked'
    assert_equal ['${BUILT_PRODUCTS_DIR}/PackageFrameworks'], rnfb_phase.input_paths
    assert_equal ['${TARGET_BUILD_DIR}/${FRAMEWORKS_FOLDER_PATH}'], rnfb_phase.output_paths
    assert_equal 1, user_project.save_count
  end

  def test_embed_phase_is_idempotent_across_repeated_pod_installs
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_add_spm_embed_phase(installer)
    rnfirebase_add_spm_embed_phase(installer)

    matching = target.shell_script_build_phases.select { |p| p.name == RNFIREBASE_SPM_EMBED_PHASE_NAME }
    assert_equal 1, matching.length
    # The second, redundant call must not re-save the pbxproj: nothing about
    # the phase actually changed, so re-saving would be needless diff churn
    # on a file consumers commit to source control.
    assert_equal 1, user_project.save_count
  end

  # ── rnfirebase_add_spm_core_to_app_target ──

  def test_add_core_noop_when_spm_not_active
    load_firebase_spm

    installer = MockInstaller.new(nil) # would raise if ever touched
    rnfirebase_add_spm_core_to_app_target(installer)
    # No error raised => returned early without walking `installer.aggregate_targets`.
  end

  def test_add_core_noop_without_cp_embed_pods_frameworks_phase
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new(['[CP] Some Other Phase'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_add_spm_core_to_app_target(installer)

    assert_empty target.package_product_dependencies
    assert_equal 0, user_project.save_count
  end

  def test_add_core_links_firebase_core_when_active_and_cp_phase_present
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_add_spm_core_to_app_target(installer)

    assert_equal 1, target.package_product_dependencies.length
    ref = target.package_product_dependencies[0]
    assert_equal 'FirebaseCore', ref.product_name
    assert_equal RNFirebaseSPM.url, ref.package.repositoryURL
    assert_equal({ kind: 'exactVersion', version: '12.10.0' }, ref.package.requirement)

    search_path = '${SYMROOT}/${CONFIGURATION}${EFFECTIVE_PLATFORM_NAME}/'
    target.build_configurations.each do |config|
      assert_includes target.build_settings(config.name)['SWIFT_INCLUDE_PATHS'], search_path
    end

    assert_equal 1, user_project.save_count
  end

  # Regression test for the missing-link bug (#9158): declaring a
  # `package_product_dependencies` entry alone tells Xcode the target
  # *depends* on the package product, but never actually links it -- that
  # requires a matching `PBXBuildFile` (with its `product_ref` pointed at the
  # same dependency) in the target's `PBXFrameworksBuildPhase`. Without it,
  # native code calling FIRApp/FIROptions directly (as Expo's generated
  # AppDelegate does) fails at the link step with "Undefined symbols ...
  # _OBJC_CLASS_$_FIRApp", even though `pod install` appears to succeed.
  def test_add_core_links_build_file_into_frameworks_build_phase
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_add_spm_core_to_app_target(installer)

    ref = target.package_product_dependencies[0]
    build_files = target.frameworks_build_phase.files
    assert_equal 1, build_files.length
    assert_same ref, build_files[0].product_ref
  end

  def test_add_core_is_idempotent_across_repeated_pod_installs
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_add_spm_core_to_app_target(installer)
    rnfirebase_add_spm_core_to_app_target(installer)

    assert_equal 1, target.package_product_dependencies.length
    # The early-exit guard (`target.package_product_dependencies.any? { ... }`)
    # must also stop a second `pod install` from double-linking the build
    # file it added on the first call.
    assert_equal 1, target.frameworks_build_phase.files.length
    # The second, redundant call must not re-save the pbxproj: nothing about
    # the target actually changed on the second pass.
    assert_equal 1, user_project.save_count
  end

  def test_stable_object_uuid_depends_only_on_the_object_role
    load_firebase_spm

    remote = rnfirebase_stable_object_uuid('remote-package:https://github.com/firebase/firebase-ios-sdk.git')
    product = rnfirebase_stable_object_uuid('product-dependency:testrnbare:FirebaseCore')
    build_file = rnfirebase_stable_object_uuid('build-file:testrnbare:FirebaseCore')

    assert_equal remote, rnfirebase_stable_object_uuid('remote-package:https://github.com/firebase/firebase-ios-sdk.git')
    assert_match(/\A[0-9A-F]{24}\z/, remote)
    assert_match(/\A[0-9A-F]{24}\z/, product)
    assert_match(/\A[0-9A-F]{24}\z/, build_file)
    refute_equal remote, product
    refute_equal product, build_file
    refute_equal(
      rnfirebase_stable_package_uuid_key(false),
      rnfirebase_stable_package_uuid_key(true)
    )
  end

  def test_assign_stable_uuid_rekeys_and_is_idempotent
    load_firebase_spm

    object = Object.new
    object.instance_variable_set(:@uuid, 'RANDOM')
    object.define_singleton_method(:uuid) { @uuid }
    objects = { 'RANDOM' => object }
    project = Object.new
    project.define_singleton_method(:objects_by_uuid) { objects }

    key = 'build-file:testrnbare:FirebaseCore'
    rnfirebase_assign_stable_uuid!(project, object, key)
    stable = rnfirebase_stable_object_uuid(key)

    assert_equal stable, object.uuid
    refute objects.key?('RANDOM')
    assert_same object, objects[stable]

    rnfirebase_assign_stable_uuid!(project, object, key)
    assert_equal stable, object.uuid
    assert_equal 1, objects.length
  end

  def test_assign_stable_uuid_does_not_steal_an_unrelated_object
    load_firebase_spm

    key = 'remote-package:https://github.com/firebase/firebase-ios-sdk.git'
    stable = rnfirebase_stable_object_uuid(key)
    occupant = Object.new
    object = Object.new
    object.instance_variable_set(:@uuid, 'RANDOM')
    object.define_singleton_method(:uuid) { @uuid }
    objects = { 'RANDOM' => object, stable => occupant }
    project = Object.new
    project.define_singleton_method(:objects_by_uuid) { objects }

    rnfirebase_assign_stable_uuid!(project, object, key)

    assert_equal 'RANDOM', object.uuid
    assert_same occupant, objects[stable]
    assert_same object, objects['RANDOM']
  end

  def test_assign_stable_uuid_ignores_objects_without_a_project_uuid_map
    load_firebase_spm

    rnfirebase_assign_stable_uuid!(Object.new, Object.new, 'build-file:testrnbare:FirebaseCore')
  end

  def test_add_core_handles_swift_include_paths_already_set_as_a_string
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    # Xcode/Xcodeproj may represent a list-type build setting as a
    # whitespace-separated String instead of an Array, depending on how the
    # consumer's project was authored -- a bare `||= [...]` default only
    # covers the `nil` case, and calling `.push` on a String raises
    # NoMethodError, crashing `pod install` for this target.
    target.build_configurations.each do |config|
      target.build_settings(config.name)['SWIFT_INCLUDE_PATHS'] = '$(inherited) $(SRCROOT)/SomeExistingPath'
    end
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_add_spm_core_to_app_target(installer)

    search_path = '${SYMROOT}/${CONFIGURATION}${EFFECTIVE_PLATFORM_NAME}/'
    target.build_configurations.each do |config|
      paths = target.build_settings(config.name)['SWIFT_INCLUDE_PATHS']
      assert_instance_of Array, paths
      assert_includes paths, '$(inherited)'
      assert_includes paths, '$(SRCROOT)/SomeExistingPath'
      assert_includes paths, search_path
    end
  end

  def test_add_core_reuses_existing_package_reference_matching_spm_url
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    existing_pkg = Xcodeproj::Project::Object::XCRemoteSwiftPackageReference.new
    existing_pkg.repositoryURL = RNFirebaseSPM.url
    existing_pkg.requirement = { kind: 'upToNextMajorVersion', minimumVersion: '12.0.0' }

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target], package_references: [existing_pkg])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_add_spm_core_to_app_target(installer)

    assert_equal 1, user_project.root_object.package_references.length
    assert_same existing_pkg, user_project.root_object.package_references[0]
    assert_equal({ kind: 'exactVersion', version: '12.10.0' }, existing_pkg.requirement)
    assert_equal 1, target.package_product_dependencies.length
    assert_same existing_pkg, target.package_product_dependencies[0].package
    assert_equal 1, user_project.save_count

    # No pre-existing product *dependency* on the target for this scenario --
    # only a pre-existing package *reference* -- so the build-file-linking
    # code path must still run and link the freshly-created dependency.
    build_files = target.frameworks_build_phase.files
    assert_equal 1, build_files.length
    assert_same target.package_product_dependencies[0], build_files[0].product_ref
  end

  def test_add_core_reuses_existing_local_umbrella_package_reference
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :umbrella)

    existing_pkg = Xcodeproj::Project::Object::XCLocalSwiftPackageReference.new
    existing_pkg.relative_path = RNFirebaseSPM.umbrella_path

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target], package_references: [existing_pkg])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_add_spm_core_to_app_target(installer)

    assert_equal [existing_pkg], user_project.root_object.package_references
    assert_equal 1, target.package_product_dependencies.length
    ref = target.package_product_dependencies[0]
    assert_equal RNFIREBASE_SPM_UMBRELLA_PRODUCT, ref.product_name
    assert_same existing_pkg, ref.package
    assert_same ref, target.frameworks_build_phase.files[0].product_ref
  end

  # Regression test for the "already-affected consumer" self-heal gap
  # (#9158 follow-up): a project that already went through a *pre-fix*
  # RNFB version has a `FirebaseCore` product dependency declared on the
  # target, but no matching `PBXBuildFile` -- the exact broken state the
  # fix above is meant to repair. The plain
  # `target.package_product_dependencies.any? { dep.product_name == ... }`
  # guard can't tell that state apart from the fully-healthy
  # already-linked one, so it was bailing out before ever adding the
  # missing build file -- meaning upgrading and running `pod install`
  # alone could never self-heal an already-affected project.
  def test_add_core_heals_existing_dependency_missing_build_file
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    existing_pkg = Xcodeproj::Project::Object::XCRemoteSwiftPackageReference.new
    existing_pkg.repositoryURL = RNFirebaseSPM.url
    existing_pkg.requirement = { kind: 'upToNextMajorVersion', minimumVersion: '12.0.0' }

    existing_ref = Xcodeproj::Project::Object::XCSwiftPackageProductDependency.new
    existing_ref.package = existing_pkg
    existing_ref.product_name = 'FirebaseCore'

    # Stale pre-fix state: dependency already declared on the target, but
    # never linked -- `frameworks_build_phase.files` (via the default empty
    # `MockFrameworksBuildPhase`) has no matching `PBXBuildFile` for it.
    target = MockTarget.new(['[CP] Embed Pods Frameworks'], package_product_dependencies: [existing_ref])
    user_project = MockUserProject.new([target], package_references: [existing_pkg])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_add_spm_core_to_app_target(installer)

    # Healed: exactly one build file added, linking the *same* pre-existing
    # dependency object -- not a fresh/duplicate one.
    build_files = target.frameworks_build_phase.files
    assert_equal 1, build_files.length
    assert_same existing_ref, build_files[0].product_ref

    # No duplicate dependency or package reference created in the process.
    assert_equal 1, target.package_product_dependencies.length
    assert_same existing_ref, target.package_product_dependencies[0]
    assert_equal 1, user_project.root_object.package_references.length
    assert_same existing_pkg, user_project.root_object.package_references[0]
    assert_equal({ kind: 'exactVersion', version: '12.10.0' }, existing_pkg.requirement)
    assert_equal 1, user_project.save_count

    search_path = '${SYMROOT}/${CONFIGURATION}${EFFECTIVE_PLATFORM_NAME}/'
    target.build_configurations.each do |config|
      assert_includes target.build_settings(config.name)['SWIFT_INCLUDE_PATHS'], search_path
    end
  end

  def test_add_core_pins_already_linked_package_to_exact_version
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    existing_pkg = Xcodeproj::Project::Object::XCRemoteSwiftPackageReference.new
    existing_pkg.repositoryURL = RNFirebaseSPM.url
    existing_pkg.requirement = { kind: 'upToNextMajorVersion', minimumVersion: '12.0.0' }

    existing_ref = Xcodeproj::Project::Object::XCSwiftPackageProductDependency.new
    existing_ref.package = existing_pkg
    existing_ref.product_name = 'FirebaseCore'

    target = MockTarget.new(['[CP] Embed Pods Frameworks'], package_product_dependencies: [existing_ref])
    build_file = Xcodeproj::Project::Object::PBXBuildFile.new
    build_file.product_ref = existing_ref
    target.frameworks_build_phase.files << build_file

    user_project = MockUserProject.new([target], package_references: [existing_pkg])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_add_spm_core_to_app_target(installer)

    assert_equal({ kind: 'exactVersion', version: '12.10.0' }, existing_pkg.requirement)
    assert_equal 1, target.package_product_dependencies.length
    assert_same existing_ref, target.package_product_dependencies[0]
    assert_equal 1, target.frameworks_build_phase.files.length
    assert_equal 1, user_project.save_count
  end

  def test_add_core_already_linked_exact_version_does_not_resave
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    existing_pkg = Xcodeproj::Project::Object::XCRemoteSwiftPackageReference.new
    existing_pkg.repositoryURL = RNFirebaseSPM.url
    existing_pkg.requirement = { kind: 'exactVersion', version: '12.10.0' }

    existing_ref = Xcodeproj::Project::Object::XCSwiftPackageProductDependency.new
    existing_ref.package = existing_pkg
    existing_ref.product_name = 'FirebaseCore'

    target = MockTarget.new(['[CP] Embed Pods Frameworks'], package_product_dependencies: [existing_ref])
    build_file = Xcodeproj::Project::Object::PBXBuildFile.new
    build_file.product_ref = existing_ref
    target.frameworks_build_phase.files << build_file

    user_project = MockUserProject.new([target], package_references: [existing_pkg])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_add_spm_core_to_app_target(installer)

    assert_equal({ kind: 'exactVersion', version: '12.10.0' }, existing_pkg.requirement)
    assert_equal 0, user_project.save_count
  end

  def test_pin_spm_package_requirement_noops_without_writable_package
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    refute rnfirebase_pin_spm_package_requirement!(nil)
    refute rnfirebase_pin_spm_package_requirement!(Object.new)
  end

  def test_pin_spm_package_requirement_noops_when_already_exact
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    pkg = Xcodeproj::Project::Object::XCRemoteSwiftPackageReference.new
    pkg.requirement = { kind: 'exactVersion', version: '12.10.0' }

    refute rnfirebase_pin_spm_package_requirement!(pkg)
    assert_equal({ kind: 'exactVersion', version: '12.10.0' }, pkg.requirement)
  end

  def test_rnfb_pod_target_predicate
    load_firebase_spm

    analytics = MockTarget.new([])
    analytics.name = 'RNFBAnalytics'
    assert rnfirebase_rnfb_pod_target?(analytics)
    app_pod = MockTarget.new([])
    app_pod.name = 'RNFBApp'
    assert rnfirebase_rnfb_pod_target?(app_pod)
    refute rnfirebase_rnfb_pod_target?(MockTarget.new([]))
    other = MockTarget.new([])
    other.name = 'React-Core'
    refute rnfirebase_rnfb_pod_target?(other)
    refute rnfirebase_rnfb_pod_target?(Object.new)
  end

  # ── rnfirebase_apply_spm_build_settings ──

  def test_apply_spm_build_settings_noop_when_spm_not_active
    load_firebase_spm

    installer = MockInstaller.new(nil) # would raise if ever touched
    rnfirebase_apply_spm_build_settings(installer)
  end

  def test_apply_spm_build_settings_normal_mode_preserves_rnfb_app_pod_probe_settings
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :remote)
    ENV.delete('RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE')

    user_target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([user_target])
    app_pod = MockTarget.new([], name: 'RNFBApp')
    app_pod.build_configurations.each do |config|
      config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] = '$(inherited) EXISTING=1'
      config.build_settings['CLANG_ENABLE_MODULES'] = 'NO'
    end
    analytics_pod = MockTarget.new([])
    analytics_pod.name = 'RNFBAnalytics'
    other_pod = MockTarget.new([])
    other_pod.name = 'React-Core'
    pods_project = MockPodsProject.new(
      uuid_prefix: 'ABCDEF',
      targets: [app_pod, analytics_pod, other_pod]
    )
    installer = MockInstaller.new(
      [MockAggregateTarget.new(user_project)],
      pods_project: pods_project
    )

    rnfirebase_apply_spm_build_settings(installer)

    user_target.build_configurations.each do |config|
      assert_includes config.build_settings['OTHER_LDFLAGS'], '-ObjC'
      assert_equal 'NO', config.build_settings['SWIFT_ENABLE_EXPLICIT_MODULES']
      assert_equal 'NO', config.build_settings['CLANG_ENABLE_EXPLICIT_MODULES']
    end
    app_pod.build_configurations.each do |config|
      assert_includes config.build_settings['OTHER_LDFLAGS'], '-ObjC'
      refute_includes config.build_settings['OTHER_LDFLAGS'], RNFIREBASE_SPM_UMBRELLA_PRODUCT
      assert_equal 'NO', config.build_settings['SWIFT_ENABLE_EXPLICIT_MODULES']
      assert_equal 'NO', config.build_settings['CLANG_ENABLE_EXPLICIT_MODULES']
      assert_equal '$(inherited) EXISTING=1', config.build_settings['GCC_PREPROCESSOR_DEFINITIONS']
      assert_equal 'NO', config.build_settings['CLANG_ENABLE_MODULES']
      assert_nil config.build_settings['SWIFT_INCLUDE_PATHS']
      assert_nil config.build_settings['FRAMEWORK_SEARCH_PATHS']
    end
    analytics_pod.build_configurations.each do |config|
      assert_includes config.build_settings['OTHER_LDFLAGS'], '-ObjC'
      assert_equal 'NO', config.build_settings['SWIFT_ENABLE_EXPLICIT_MODULES']
      assert_equal 'NO', config.build_settings['CLANG_ENABLE_EXPLICIT_MODULES']
    end
    other_pod.build_configurations.each do |config|
      refute_includes rnfirebase_build_setting_list(config.build_settings['OTHER_LDFLAGS']), '-ObjC'
      assert_equal 'NO', config.build_settings['SWIFT_ENABLE_EXPLICIT_MODULES']
      assert_equal 'NO', config.build_settings['CLANG_ENABLE_EXPLICIT_MODULES']
    end
    assert_equal 1, user_project.save_count
    # post_integrate runs after CocoaPods writes Pods.xcodeproj -- in-memory
    # mutations here are lost unless the Pods project is saved too.
    assert_equal 1, pods_project.save_count
  end

  def test_apply_spm_build_settings_is_idempotent_when_already_configured
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    user_target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_target.build_configurations.each do |config|
      config.build_settings['OTHER_LDFLAGS'] = '$(inherited) -ObjC'
      config.build_settings['SWIFT_ENABLE_EXPLICIT_MODULES'] = 'NO'
      config.build_settings['CLANG_ENABLE_EXPLICIT_MODULES'] = 'NO'
    end
    user_project = MockUserProject.new([user_target])
    analytics_pod = MockTarget.new([], name: 'RNFBAnalytics')
    analytics_pod.build_configurations.each do |config|
      config.build_settings['OTHER_LDFLAGS'] = '$(inherited) -ObjC'
      config.build_settings['SWIFT_ENABLE_EXPLICIT_MODULES'] = 'NO'
      config.build_settings['CLANG_ENABLE_EXPLICIT_MODULES'] = 'NO'
    end
    other_pod = MockTarget.new([], name: 'React-Core')
    other_pod.build_configurations.each do |config|
      config.build_settings['SWIFT_ENABLE_EXPLICIT_MODULES'] = 'NO'
      config.build_settings['CLANG_ENABLE_EXPLICIT_MODULES'] = 'NO'
    end
    pods_project = MockPodsProject.new(uuid_prefix: 'ABCDEF', targets: [analytics_pod, other_pod])
    installer = MockInstaller.new(
      [MockAggregateTarget.new(user_project)],
      pods_project: pods_project
    )

    rnfirebase_apply_spm_build_settings(installer)

    # OTHER_LDFLAGS already had -ObjC and explicit modules were already NO,
    # so the user project must not be re-saved.
    assert_equal 0, user_project.save_count
    assert_equal 0, pods_project.save_count
    user_target.build_configurations.each do |config|
      assert_equal '$(inherited) -ObjC', config.build_settings['OTHER_LDFLAGS']
    end
    analytics_pod.build_configurations.each do |config|
      assert_equal '$(inherited) -ObjC', config.build_settings['OTHER_LDFLAGS']
    end
    other_pod.build_configurations.each do |config|
      refute_includes rnfirebase_build_setting_list(config.build_settings['OTHER_LDFLAGS']), '-ObjC'
    end
  end

  def test_apply_spm_build_settings_tolerates_missing_pods_project
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    user_target = MockTarget.new(['[CP] Embed Pods Frameworks'], name: 'testing')
    user_project = MockUserProject.new([user_target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_apply_spm_build_settings(installer)

    assert_equal 1, user_project.save_count
    assert_equal 'NO', user_target.build_settings('Debug')['SWIFT_ENABLE_EXPLICIT_MODULES']
    assert_includes user_target.build_settings('Debug')['OTHER_LDFLAGS'], '-ObjC'
  end

  def test_apply_spm_build_settings_injects_dynamic_probe_compile_assertions_only_into_rnfb_app
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :umbrella)
    ENV['RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE'] = '1'

    app = MockTarget.new([], name: 'RNFBApp')
    app.build_configurations.each do |config|
      config.build_settings['SWIFT_INCLUDE_PATHS'] = '$(inherited) $(SRCROOT)/ExistingSwiftModules'
      config.build_settings['FRAMEWORK_SEARCH_PATHS'] = '$(inherited) $(SRCROOT)/ExistingFrameworks'
      config.build_settings['OTHER_LDFLAGS'] = '$(inherited) -framework ExistingFramework'
    end
    analytics = MockTarget.new([], name: 'RNFBAnalytics')
    pods_project = MockPodsProject.new(uuid_prefix: 'ABCDEF', targets: [app, analytics])
    pods_project.root_object = MockRootObject.new
    installer = MockInstaller.new([], pods_project: pods_project)

    rnfirebase_apply_spm_build_settings(installer)
    rnfirebase_apply_spm_build_settings(installer)

    app.build_configurations.each do |config|
      settings = config.build_settings
      definitions = rnfirebase_build_setting_list(settings['GCC_PREPROCESSOR_DEFINITIONS'])
      assert_equal 1, definitions.count('RNFB_DYNAMIC_FIREBASE_PROBE=1')
      assert_equal 'YES', settings['CLANG_ENABLE_MODULES']
      assert_equal [
        '$(inherited)',
        '$(SRCROOT)/ExistingSwiftModules',
        '${BUILD_DIR}/${CONFIGURATION}${EFFECTIVE_PLATFORM_NAME}',
        '${BUILD_DIR}/${CONFIGURATION}${EFFECTIVE_PLATFORM_NAME}/RNFBFirebase.swiftmodule'
      ], rnfirebase_build_setting_list(settings['SWIFT_INCLUDE_PATHS'])
      assert_equal [
        '$(inherited)',
        '$(SRCROOT)/ExistingFrameworks',
        '${BUILD_DIR}/${CONFIGURATION}${EFFECTIVE_PLATFORM_NAME}/PackageFrameworks'
      ], rnfirebase_build_setting_list(settings['FRAMEWORK_SEARCH_PATHS'])
      ldflags = rnfirebase_build_setting_list(settings['OTHER_LDFLAGS'])
      assert_equal [
        '$(inherited)',
        '-framework',
        'ExistingFramework',
        '-ObjC',
        '-framework',
        RNFIREBASE_SPM_UMBRELLA_PRODUCT
      ], ldflags
      assert_equal 1, ldflags.count(RNFIREBASE_SPM_UMBRELLA_PRODUCT)
    end
    analytics.build_configurations.each do |config|
      settings = config.build_settings
      refute_includes rnfirebase_build_setting_list(settings['GCC_PREPROCESSOR_DEFINITIONS']),
                      'RNFB_DYNAMIC_FIREBASE_PROBE=1'
      refute_includes rnfirebase_build_setting_list(settings['SWIFT_INCLUDE_PATHS']),
                      '${BUILD_DIR}/${CONFIGURATION}${EFFECTIVE_PLATFORM_NAME}'
      refute_includes rnfirebase_build_setting_list(settings['FRAMEWORK_SEARCH_PATHS']),
                      '${BUILD_DIR}/${CONFIGURATION}${EFFECTIVE_PLATFORM_NAME}/PackageFrameworks'
      refute_includes rnfirebase_build_setting_list(settings['OTHER_LDFLAGS']),
                      RNFIREBASE_SPM_UMBRELLA_PRODUCT
      refute_includes rnfirebase_build_setting_list(settings['SWIFT_INCLUDE_PATHS']),
                      '${BUILD_DIR}/${CONFIGURATION}${EFFECTIVE_PLATFORM_NAME}/RNFBFirebase.swiftmodule'
    end
    order_targets = pods_project.targets.select { |candidate| candidate.name == RNFIREBASE_SPM_PROBE_ORDER_TARGET }
    assert_equal 1, order_targets.length
    order_target = order_targets.fetch(0)
    assert_empty order_target.package_product_dependencies
    product_edges = order_target.dependencies.select(&:product_ref)
    assert_equal 1, product_edges.length
    assert_equal RNFIREBASE_SPM_UMBRELLA_PRODUCT, product_edges.fetch(0).product_ref.product_name
    assert_equal RNFirebaseSPM.umbrella_path, product_edges.fetch(0).product_ref.package.relative_path
    assert_equal 1, pods_project.root_object.package_references.length
    assert_empty app.package_product_dependencies
    app_edges = app.dependencies.select { |dep| dep.target == order_target }
    assert_equal 1, app_edges.length
    assert_empty(app.dependencies.select(&:product_ref))
    assert_empty analytics.dependencies
    assert_equal 1, pods_project.save_count
  end

  # ── RNFB_DYNAMIC_FIREBASE_PROBE Swift compilation condition ──

  def probe_condition
    RNFIREBASE_SPM_PROBE_SWIFT_CONDITION
  end

  def test_probe_swift_condition_constant_matches_gcc_define_name
    load_firebase_spm

    assert_equal 'RNFB_DYNAMIC_FIREBASE_PROBE', probe_condition
    assert_equal 'SWIFT_ACTIVE_COMPILATION_CONDITIONS', RNFIREBASE_SWIFT_CONDITIONS_SETTING
  end

  def test_set_probe_swift_condition_adds_once_and_preserves_inherited_values
    load_firebase_spm

    nil_settings = {}
    string_settings = { 'SWIFT_ACTIVE_COMPILATION_CONDITIONS' => '$(inherited) DEBUG' }
    array_settings = { 'SWIFT_ACTIVE_COMPILATION_CONDITIONS' => ['$(inherited)', 'DEBUG'] }

    [nil_settings, string_settings, array_settings].each do |settings|
      assert rnfirebase_set_probe_swift_condition(settings, true)
      refute rnfirebase_set_probe_swift_condition(settings, true), 'second add must not change anything'
    end

    assert_equal '$(inherited) RNFB_DYNAMIC_FIREBASE_PROBE', nil_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS']
    assert_equal '$(inherited) DEBUG RNFB_DYNAMIC_FIREBASE_PROBE',
                 string_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS']
    assert_equal ['$(inherited)', 'DEBUG', 'RNFB_DYNAMIC_FIREBASE_PROBE'],
                 array_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS'],
                 'an Array value must stay an Array'
  end

  def test_set_probe_swift_condition_removal_restores_the_original_value
    load_firebase_spm

    added_to_nil = {}
    rnfirebase_set_probe_swift_condition(added_to_nil, true)
    added_to_debug = { 'SWIFT_ACTIVE_COMPILATION_CONDITIONS' => '$(inherited) DEBUG' }
    rnfirebase_set_probe_swift_condition(added_to_debug, true)

    assert rnfirebase_set_probe_swift_condition(added_to_nil, false)
    assert rnfirebase_set_probe_swift_condition(added_to_debug, false)

    assert_empty added_to_nil
    assert_equal '$(inherited) DEBUG', added_to_debug['SWIFT_ACTIVE_COMPILATION_CONDITIONS']
  end

  # Round trip (add, then remove) per authored shape. The key is read back with
  # `eql?` so a String/Array form change fails.
  def test_set_probe_swift_condition_round_trip_restores_string_and_array_forms
    load_firebase_spm
    key = 'SWIFT_ACTIVE_COMPILATION_CONDITIONS'

    [
      '$(inherited) DEBUG',
      'DEBUG',
      ['$(inherited)', 'DEBUG'],
      ['DEBUG'],
      ['$(inherited)'],
      ['$(inherited)', 'DEBUG', 'OTHER'],
      # The token only counts as present as a whole entry. A longer entry that
      # contains it (suffix or prefix variant) is another condition: add still
      # appends the real token and remove leaves the other entry alone.
      '$(inherited) X_RNFB_DYNAMIC_FIREBASE_PROBE',
      '$(inherited) RNFB_DYNAMIC_FIREBASE_PROBE_X',
      'RNFB_DYNAMIC_FIREBASE_PROBE_X',
      ['$(inherited)', 'X_RNFB_DYNAMIC_FIREBASE_PROBE'],
      ['RNFB_DYNAMIC_FIREBASE_PROBE_X']
    ].each do |original|
      settings = { key => original.dup }
      assert rnfirebase_set_probe_swift_condition(settings, true)
      assert rnfirebase_set_probe_swift_condition(settings, false)

      assert_equal original, settings[key], "round trip must restore #{original.inspect}"
      assert_equal original.class, settings[key].class
    end
  end

  # Exact add/remove outcomes for entries that merely contain the token.
  def test_set_probe_swift_condition_matches_whole_entries_only
    load_firebase_spm
    key = 'SWIFT_ACTIVE_COMPILATION_CONDITIONS'

    suffix = { key => '$(inherited) X_RNFB_DYNAMIC_FIREBASE_PROBE' }
    assert rnfirebase_set_probe_swift_condition(suffix, true)
    assert_equal '$(inherited) X_RNFB_DYNAMIC_FIREBASE_PROBE RNFB_DYNAMIC_FIREBASE_PROBE', suffix[key]

    prefix = { key => ['RNFB_DYNAMIC_FIREBASE_PROBE_X'] }
    assert rnfirebase_set_probe_swift_condition(prefix, true)
    assert_equal %w[RNFB_DYNAMIC_FIREBASE_PROBE_X RNFB_DYNAMIC_FIREBASE_PROBE], prefix[key]

    # Removal leaves the longer entry in place and reports no change when it is
    # the only match.
    only_longer = { key => '$(inherited) X_RNFB_DYNAMIC_FIREBASE_PROBE' }
    refute rnfirebase_set_probe_swift_condition(only_longer, false)
    assert_equal '$(inherited) X_RNFB_DYNAMIC_FIREBASE_PROBE', only_longer[key]

    both = { key => '$(inherited) X_RNFB_DYNAMIC_FIREBASE_PROBE RNFB_DYNAMIC_FIREBASE_PROBE' }
    assert rnfirebase_set_probe_swift_condition(both, false)
    assert_equal '$(inherited) X_RNFB_DYNAMIC_FIREBASE_PROBE', both[key]

    both_array = { key => %w[RNFB_DYNAMIC_FIREBASE_PROBE_X RNFB_DYNAMIC_FIREBASE_PROBE] }
    assert rnfirebase_set_probe_swift_condition(both_array, false)
    assert_equal ['RNFB_DYNAMIC_FIREBASE_PROBE_X'], both_array[key]
  end

  # A hand-edited doubled token: add sees it as present and writes nothing,
  # remove drops every copy (and the key once nothing else is left).
  def test_set_probe_swift_condition_doubled_token_add_is_noop_and_remove_drops_both
    load_firebase_spm
    key = 'SWIFT_ACTIVE_COMPILATION_CONDITIONS'
    token = 'RNFB_DYNAMIC_FIREBASE_PROBE'

    doubled_array = { key => [token, token] }
    refute rnfirebase_set_probe_swift_condition(doubled_array, true)
    assert_equal [token, token], doubled_array[key]
    assert rnfirebase_set_probe_swift_condition(doubled_array, false)
    assert_empty doubled_array

    doubled_string = { key => "$(inherited) #{token} DEBUG #{token}" }
    refute rnfirebase_set_probe_swift_condition(doubled_string, true)
    assert_equal "$(inherited) #{token} DEBUG #{token}", doubled_string[key]
    assert rnfirebase_set_probe_swift_condition(doubled_string, false)
    assert_equal '$(inherited) DEBUG', doubled_string[key]
  end

  # String values are split on whitespace when the token is added and re-joined
  # with single spaces, so an authored String with tabs or repeated spaces is
  # normalized (not byte-exact) after a probe then flag-off round trip.
  def test_set_probe_swift_condition_normalizes_string_whitespace
    load_firebase_spm
    key = 'SWIFT_ACTIVE_COMPILATION_CONDITIONS'

    settings = { key => "$(inherited)  DEBUG\tOTHER" }
    assert rnfirebase_set_probe_swift_condition(settings, true)
    assert_equal '$(inherited) DEBUG OTHER RNFB_DYNAMIC_FIREBASE_PROBE', settings[key]
    assert rnfirebase_set_probe_swift_condition(settings, false)
    assert_equal '$(inherited) DEBUG OTHER', settings[key]
  end

  # Add writes `$(inherited) <token>` for an unset value, which is the same
  # String an authored String `$(inherited)` ends up as. The two cannot be told
  # apart afterwards. Removal picks "was unset" so a project that never had the
  # setting (the checked-in testrnbare) stays byte-identical; an authored String
  # `$(inherited)` becomes unset, which resolves to the same conditions. An
  # authored Array `$(inherited)` is distinguishable (add never writes an Array
  # for an unset value) and is kept.
  def test_set_probe_swift_condition_removal_ambiguity_pins_unset_for_string_inherited
    load_firebase_spm
    key = 'SWIFT_ACTIVE_COMPILATION_CONDITIONS'

    unset = {}
    explicit_string = { key => '$(inherited)' }
    explicit_array = { key => ['$(inherited)'] }
    [unset, explicit_string, explicit_array].each do |settings|
      rnfirebase_set_probe_swift_condition(settings, true)
      rnfirebase_set_probe_swift_condition(settings, false)
    end

    assert_empty unset
    assert_empty explicit_string
    assert_equal({ key => ['$(inherited)'] }, explicit_array)
  end

  # Empty and blank authored values read as unset (`$(inherited)` only), so
  # after add then remove the key is deleted rather than restored as written.
  def test_set_probe_swift_condition_removal_turns_empty_and_blank_values_into_unset
    load_firebase_spm
    key = 'SWIFT_ACTIVE_COMPILATION_CONDITIONS'

    empty_string = { key => '' }
    blank_string = { key => '  ' }
    empty_array = { key => [] }
    [empty_string, blank_string, empty_array].each do |settings|
      assert rnfirebase_set_probe_swift_condition(settings, true)
      assert_equal '$(inherited) RNFB_DYNAMIC_FIREBASE_PROBE', settings[key]
      assert rnfirebase_set_probe_swift_condition(settings, false)
    end

    assert_empty empty_string
    assert_empty blank_string
    assert_empty empty_array
  end

  def test_set_probe_swift_condition_removal_deletes_key_when_only_the_condition_was_set
    load_firebase_spm
    key = 'SWIFT_ACTIVE_COMPILATION_CONDITIONS'

    only_string = { key => 'RNFB_DYNAMIC_FIREBASE_PROBE' }
    only_array = { key => ['RNFB_DYNAMIC_FIREBASE_PROBE'] }

    assert rnfirebase_set_probe_swift_condition(only_string, false)
    assert rnfirebase_set_probe_swift_condition(only_array, false)

    assert_empty only_string
    assert_empty only_array
  end

  def test_set_probe_swift_condition_removal_is_noop_without_the_condition
    load_firebase_spm

    absent = {}
    other = { 'SWIFT_ACTIVE_COMPILATION_CONDITIONS' => '$(inherited) DEBUG' }

    refute rnfirebase_set_probe_swift_condition(absent, false)
    refute rnfirebase_set_probe_swift_condition(other, false)

    assert_empty absent
    assert_equal '$(inherited) DEBUG', other['SWIFT_ACTIVE_COMPILATION_CONDITIONS']
  end

  def test_apply_spm_build_settings_probe_sets_swift_condition_only_on_rnfb_app_pod
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :umbrella)
    ENV['RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE'] = '1'

    app = MockTarget.new([], name: 'RNFBApp')
    app.build_configurations.each do |config|
      config.build_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS'] = '$(inherited) DEBUG'
    end
    analytics = MockTarget.new([], name: 'RNFBAnalytics')
    pods_project = MockPodsProject.new(uuid_prefix: 'ABCDEF', targets: [app, analytics])
    pods_project.root_object = MockRootObject.new
    installer = MockInstaller.new([], pods_project: pods_project)

    rnfirebase_apply_spm_build_settings(installer)
    rnfirebase_apply_spm_build_settings(installer)

    app.build_configurations.each do |config|
      conditions = rnfirebase_build_setting_list(config.build_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS'])
      assert_equal ['$(inherited)', 'DEBUG', probe_condition], conditions
      definitions = rnfirebase_build_setting_list(config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'])
      assert_equal 1, definitions.count('RNFB_DYNAMIC_FIREBASE_PROBE=1')
    end
    analytics.build_configurations.each do |config|
      assert_nil config.build_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS']
    end
  end

  def test_apply_spm_build_settings_flag_off_emits_no_swift_condition
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :remote)

    user_target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    app = MockTarget.new([], name: 'RNFBApp')
    pods_project = MockPodsProject.new(uuid_prefix: 'ABCDEF', targets: [app])
    installer = MockInstaller.new([MockAggregateTarget.new(MockUserProject.new([user_target]))],
                                  pods_project: pods_project)

    rnfirebase_apply_spm_build_settings(installer)

    (user_target.build_configurations + app.build_configurations).each do |config|
      assert_nil config.build_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS']
    end
  end

  def test_sync_probe_swift_condition_sets_it_on_app_targets_in_probe_mode
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :umbrella)
    ENV['RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE'] = '1'

    app = MockTarget.new([], name: 'testrnbare')
    app.build_settings('Debug')['SWIFT_ACTIVE_COMPILATION_CONDITIONS'] = '$(inherited) DEBUG'
    user_project = MockUserProject.new([app])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_sync_probe_swift_condition_on_app_targets(installer)

    assert_equal '$(inherited) DEBUG RNFB_DYNAMIC_FIREBASE_PROBE',
                 app.build_settings('Debug')['SWIFT_ACTIVE_COMPILATION_CONDITIONS']
    assert_equal '$(inherited) RNFB_DYNAMIC_FIREBASE_PROBE',
                 app.build_settings('Release')['SWIFT_ACTIVE_COMPILATION_CONDITIONS']
    assert_equal 1, user_project.save_count
  end

  def test_sync_probe_swift_condition_is_idempotent_across_repeated_pod_installs
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :umbrella)
    ENV['RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE'] = '1'

    key = 'SWIFT_ACTIVE_COMPILATION_CONDITIONS'
    # Two native targets: every target in the user project must be synced, not
    # just the first one.
    app = MockTarget.new([], name: 'testrnbare')
    extension = MockTarget.new([], name: 'testrnbareExtension')
    extension.build_settings('Debug')[key] = '$(inherited) DEBUG'
    user_project = MockUserProject.new([app, extension])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    3.times { rnfirebase_sync_probe_swift_condition_on_app_targets(installer) }

    [app, extension].each do |target|
      target.build_configurations.each do |config|
        conditions = rnfirebase_build_setting_list(config.build_settings[key])
        assert_equal 1, conditions.count(probe_condition), "#{target.name} #{config.name}"
        assert_includes conditions, '$(inherited)'
      end
    end
    assert_equal '$(inherited) RNFB_DYNAMIC_FIREBASE_PROBE', app.build_settings('Debug')[key]
    assert_equal '$(inherited) RNFB_DYNAMIC_FIREBASE_PROBE', app.build_settings('Release')[key]
    assert_equal '$(inherited) DEBUG RNFB_DYNAMIC_FIREBASE_PROBE', extension.build_settings('Debug')[key]
    assert_equal '$(inherited) RNFB_DYNAMIC_FIREBASE_PROBE', extension.build_settings('Release')[key]
    assert_equal 1, user_project.save_count, 'repeated installs must change nothing after the first'

    # Flag off: both targets are restored, then a second flag-off install is a no-op.
    ENV.delete('RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE')
    RNFirebaseSPM.reset!
    2.times { rnfirebase_sync_probe_swift_condition_on_app_targets(installer) }

    assert_nil app.build_settings('Debug')[key]
    assert_nil app.build_settings('Release')[key]
    assert_equal '$(inherited) DEBUG', extension.build_settings('Debug')[key]
    assert_nil extension.build_settings('Release')[key]
    assert_equal 2, user_project.save_count
  end

  def test_sync_probe_swift_condition_flag_off_emits_nothing_and_does_not_save
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :remote)

    app = MockTarget.new([], name: 'testrnbare')
    app.build_settings('Debug')['SWIFT_ACTIVE_COMPILATION_CONDITIONS'] = '$(inherited) DEBUG'
    user_project = MockUserProject.new([app])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_sync_probe_swift_condition_on_app_targets(installer)

    assert_equal '$(inherited) DEBUG', app.build_settings('Debug')['SWIFT_ACTIVE_COMPILATION_CONDITIONS']
    assert_nil app.build_settings('Release')['SWIFT_ACTIVE_COMPILATION_CONDITIONS']
    assert_equal 0, user_project.save_count
  end

  def test_sync_probe_swift_condition_env_set_without_umbrella_mode_emits_nothing
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :remote)
    ENV['RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE'] = '1'

    app = MockTarget.new([], name: 'testrnbare')
    installer = MockInstaller.new([MockAggregateTarget.new(MockUserProject.new([app]))])

    rnfirebase_sync_probe_swift_condition_on_app_targets(installer)

    app.build_configurations.each { |config| assert_nil config.build_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS'] }
  end

  def test_sync_probe_swift_condition_removes_leftover_after_probe_run
    load_firebase_spm
    app = MockTarget.new([], name: 'testrnbare')
    app.build_settings('Debug')['SWIFT_ACTIVE_COMPILATION_CONDITIONS'] = '$(inherited) DEBUG'
    user_project = MockUserProject.new([app])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    # Probe install writes the condition into the checked-in app project.
    RNFirebaseSPM.activate!('12.10.0', mode: :umbrella)
    ENV['RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE'] = '1'
    rnfirebase_sync_probe_swift_condition_on_app_targets(installer)
    assert_includes rnfirebase_build_setting_list(app.build_settings('Debug')['SWIFT_ACTIVE_COMPILATION_CONDITIONS']),
                    probe_condition

    # A later flag-off install (remote SPM, then SPM disabled) removes it again.
    ENV.delete('RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE')
    RNFirebaseSPM.reset!
    RNFirebaseSPM.activate!('12.10.0', mode: :remote)
    rnfirebase_sync_probe_swift_condition_on_app_targets(installer)
    assert_equal '$(inherited) DEBUG', app.build_settings('Debug')['SWIFT_ACTIVE_COMPILATION_CONDITIONS']
    assert_nil app.build_settings('Release')['SWIFT_ACTIVE_COMPILATION_CONDITIONS']

    ENV['RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE'] = '1'
    RNFirebaseSPM.reset!
    RNFirebaseSPM.activate!('12.10.0', mode: :umbrella)
    rnfirebase_sync_probe_swift_condition_on_app_targets(installer)
    RNFirebaseSPM.reset!
    rnfirebase_sync_probe_swift_condition_on_app_targets(installer)
    assert_equal '$(inherited) DEBUG', app.build_settings('Debug')['SWIFT_ACTIVE_COMPILATION_CONDITIONS']
    assert_nil app.build_settings('Release')['SWIFT_ACTIVE_COMPILATION_CONDITIONS']
  end

  def test_run_spm_user_project_hooks_syncs_probe_swift_condition_after_build_settings
    load_firebase_spm
    Object.define_method(:rnfirebase_add_spm_embed_phase) { |*| nil }
    Object.define_method(:rnfirebase_verify_spm_embed_phase_applied!) { |*| nil }
    Object.define_method(:rnfirebase_add_spm_core_to_app_target) { |*| nil }
    Object.define_method(:rnfirebase_remove_spm_core_from_app_target) { |*| nil }
    Object.define_method(:rnfirebase_fix_spm_archive_signature_collision) { |*| nil }
    Object.define_method(:rnfirebase_apply_spm_build_settings) { |*| nil }
    RNFirebaseSPM.activate!('12.10.0', mode: :umbrella)
    ENV['RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE'] = '1'

    app = MockTarget.new([], name: 'testrnbare')
    installer = MockInstaller.new([MockAggregateTarget.new(MockUserProject.new([app]))])

    rnfirebase_run_spm_user_project_hooks(installer)

    app.build_configurations.each do |config|
      assert_includes rnfirebase_build_setting_list(config.build_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS']),
                      probe_condition
    end
  end

  def test_sync_probe_swift_condition_skips_aggregate_targets_without_a_user_project
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :umbrella)
    ENV['RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE'] = '1'

    app = MockTarget.new([], name: 'testrnbare')
    user_project = MockUserProject.new([app])
    installer = MockInstaller.new([MockAggregateTarget.new(nil, name: 'Pods-no-project'),
                                   MockAggregateTarget.new(user_project)])

    rnfirebase_sync_probe_swift_condition_on_app_targets(installer)

    assert_equal 1, user_project.save_count
    app.build_configurations.each do |config|
      assert_includes rnfirebase_build_setting_list(config.build_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS']),
                      probe_condition
    end
  end

  def test_run_spm_user_project_hooks_does_not_warn_probe_swift_condition_without_user_project
    load_firebase_spm
    Object.define_method(:rnfirebase_add_spm_embed_phase) { |*| nil }
    Object.define_method(:rnfirebase_verify_spm_embed_phase_applied!) { |*| nil }
    Object.define_method(:rnfirebase_add_spm_core_to_app_target) { |*| nil }
    Object.define_method(:rnfirebase_remove_spm_core_from_app_target) { |*| nil }
    Object.define_method(:rnfirebase_fix_spm_archive_signature_collision) { |*| nil }
    Object.define_method(:rnfirebase_apply_spm_build_settings) { |*| nil }
    Pod::UI.warnings.clear

    %i[remote umbrella].each do |mode|
      RNFirebaseSPM.reset!
      RNFirebaseSPM.activate!('12.10.0', mode: mode)
      ENV['RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE'] = mode == :umbrella ? '1' : nil
      installer = MockInstaller.new([MockAggregateTarget.new(nil)])

      rnfirebase_run_spm_user_project_hooks(installer)
    end

    assert_empty(Pod::UI.warnings.select { |message| message.include?('RNFB_DYNAMIC_FIREBASE_PROBE') })
  end

  def test_run_spm_user_project_hooks_warns_on_probe_swift_condition_failure
    load_firebase_spm
    Object.define_method(:rnfirebase_add_spm_embed_phase) { |*| nil }
    Object.define_method(:rnfirebase_verify_spm_embed_phase_applied!) { |*| nil }
    Object.define_method(:rnfirebase_add_spm_core_to_app_target) { |*| nil }
    Object.define_method(:rnfirebase_remove_spm_core_from_app_target) { |*| nil }
    Object.define_method(:rnfirebase_fix_spm_archive_signature_collision) { |*| nil }
    Object.define_method(:rnfirebase_apply_spm_build_settings) { |*| nil }
    Object.define_method(:rnfirebase_sync_probe_swift_condition_on_app_targets) { |*| raise 'condition boom' }
    Pod::UI.warnings.clear

    rnfirebase_run_spm_user_project_hooks(MockInstaller.new([]))

    warning = Pod::UI.warnings.find { |message| message.include?('RNFB_DYNAMIC_FIREBASE_PROBE') }
    refute_nil warning
    assert_includes warning, 'condition boom'
  end

  # ── rnfirebase_remove_spm_core_from_app_target (the fix for CP-149: undoes
  #    rnfirebase_add_spm_core_to_app_target once SPM is disabled, so a stale
  #    app-target FirebaseCore SPM link committed from a prior SPM-mode
  #    `pod install` doesn't collide with a fresh CocoaPods-only resolve --
  #    see "redefinition of module 'Firebase'" / duplicate App-Intents-metadata
  #    build commands) ──

  def test_remove_core_noop_when_spm_active_and_no_stale_probe_link
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :remote)

    # Remote SPM still walks targets to drop a leftover local probe link, but
    # with an empty aggregate list there is nothing to touch.
    installer = MockInstaller.new([])
    rnfirebase_remove_spm_core_from_app_target(installer)
  end

  def test_remove_core_noop_when_no_stale_dependency_present
    load_firebase_spm

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_remove_spm_core_from_app_target(installer)

    assert_empty target.package_product_dependencies
    assert_equal 0, user_project.save_count
  end

  def test_remove_core_removes_stale_dependency_and_orphaned_package_reference
    load_firebase_spm

    # Simulate the state left behind by a prior SPM-mode `pod install`: the
    # app target still has an explicit FirebaseCore product dependency, and
    # the project still has the backing package reference.
    pkg = Xcodeproj::Project::Object::XCRemoteSwiftPackageReference.new
    pkg.repositoryURL = RNFirebaseSPM.url
    ref = Xcodeproj::Project::Object::XCSwiftPackageProductDependency.new
    ref.product_name = 'FirebaseCore'
    ref.package = pkg

    target = MockTarget.new(['[CP] Embed Pods Frameworks'], package_product_dependencies: [ref])
    user_project = MockUserProject.new([target], package_references: [pkg])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_remove_spm_core_from_app_target(installer)

    assert_empty target.package_product_dependencies
    assert_empty user_project.root_object.package_references
    assert_equal 1, user_project.save_count
  end

  # Regression test for the dangling-PBXBuildFile bug found in review of #9158:
  # `rnfirebase_add_spm_core_to_app_target` links FirebaseCore by appending both
  # a package product dependency AND a matching PBXBuildFile to the target's
  # Frameworks build phase. Undoing that (this function) must remove both --
  # `ref.remove_from_project` alone only nils out the build file's product_ref,
  # it doesn't delete the now-useless PBXBuildFile itself.
  def test_remove_core_removes_orphaned_build_file_from_frameworks_build_phase
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    # First, SPM-enable: this is the real add path, and it's the only thing
    # that creates the PBXBuildFile this test is checking gets cleaned up.
    rnfirebase_add_spm_core_to_app_target(installer)
    assert_equal 1, target.frameworks_build_phase.files.length

    # Then, SPM-disable (e.g. `$RNFirebaseDisableSPM = true` on a later `pod install`).
    RNFirebaseSPM.reset!
    rnfirebase_remove_spm_core_from_app_target(installer)

    assert_empty target.package_product_dependencies
    assert_empty target.frameworks_build_phase.files
  end

  def test_remove_core_leaves_package_reference_when_still_used_by_another_target
    load_firebase_spm

    pkg = Xcodeproj::Project::Object::XCRemoteSwiftPackageReference.new
    pkg.repositoryURL = RNFirebaseSPM.url

    stale_ref = Xcodeproj::Project::Object::XCSwiftPackageProductDependency.new
    stale_ref.product_name = 'FirebaseCore'
    stale_ref.package = pkg

    other_ref = Xcodeproj::Project::Object::XCSwiftPackageProductDependency.new
    other_ref.product_name = 'FirebaseAuth'
    other_ref.package = pkg

    target = MockTarget.new(['[CP] Embed Pods Frameworks'], package_product_dependencies: [stale_ref])
    other_target = MockTarget.new(['[CP] Embed Pods Frameworks'], package_product_dependencies: [other_ref],
                                                                  name: 'other')
    user_project = MockUserProject.new([target, other_target], package_references: [pkg])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_remove_spm_core_from_app_target(installer)

    assert_empty target.package_product_dependencies
    assert_equal [other_ref], other_target.package_product_dependencies
    # Still referenced by `other_target`'s product dependency, so it must stay.
    assert_equal [pkg], user_project.root_object.package_references
  end

  def test_remove_core_ignores_dependencies_from_a_different_package_url
    load_firebase_spm

    unrelated_pkg = Xcodeproj::Project::Object::XCRemoteSwiftPackageReference.new
    unrelated_pkg.repositoryURL = 'https://github.com/some/other-package.git'
    unrelated_ref = Xcodeproj::Project::Object::XCSwiftPackageProductDependency.new
    unrelated_ref.product_name = 'FirebaseCore'
    unrelated_ref.package = unrelated_pkg

    target = MockTarget.new(['[CP] Embed Pods Frameworks'], package_product_dependencies: [unrelated_ref])
    user_project = MockUserProject.new([target], package_references: [unrelated_pkg])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_remove_spm_core_from_app_target(installer)

    assert_equal [unrelated_ref], target.package_product_dependencies
    assert_equal [unrelated_pkg], user_project.root_object.package_references
  end

  def stale_remote_core_link
    pkg = Xcodeproj::Project::Object::XCRemoteSwiftPackageReference.new
    pkg.repositoryURL = RNFirebaseSPM.url
    ref = Xcodeproj::Project::Object::XCSwiftPackageProductDependency.new
    ref.product_name = 'FirebaseCore'
    ref.package = pkg
    [pkg, ref]
  end

  def stale_local_umbrella_link
    pkg = Xcodeproj::Project::Object::XCLocalSwiftPackageReference.new
    pkg.relative_path = RNFirebaseSPM.umbrella_path
    ref = Xcodeproj::Project::Object::XCSwiftPackageProductDependency.new
    ref.product_name = RNFIREBASE_SPM_UMBRELLA_PRODUCT
    ref.package = pkg
    [pkg, ref]
  end

  def test_remove_core_drops_superseded_remote_link_when_probe_umbrella_active
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :umbrella)

    pkg, ref = stale_remote_core_link
    target = MockTarget.new(['[CP] Embed Pods Frameworks'], package_product_dependencies: [ref])
    user_project = MockUserProject.new([target], package_references: [pkg])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_remove_spm_core_from_app_target(installer)

    assert_empty target.package_product_dependencies
    assert_empty user_project.root_object.package_references
    assert_equal 1, user_project.save_count
    assert(Pod::UI.messages.any? { |m| m.include?('SPM probe umbrella active') })
  end

  def test_remove_core_drops_leftover_local_umbrella_link_when_remote_spm_active
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :remote)

    pkg, ref = stale_local_umbrella_link
    target = MockTarget.new(['[CP] Embed Pods Frameworks'], package_product_dependencies: [ref])
    user_project = MockUserProject.new([target], package_references: [pkg])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_remove_spm_core_from_app_target(installer)

    assert_empty target.package_product_dependencies
    assert_empty user_project.root_object.package_references
    assert_equal 1, user_project.save_count
    assert(Pod::UI.messages.any? { |m| m.include?('SPM remote active') })
  end

  def test_remove_core_keeps_remote_core_link_when_remote_spm_active
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :remote)

    pkg, ref = stale_remote_core_link
    target = MockTarget.new(['[CP] Embed Pods Frameworks'], package_product_dependencies: [ref])
    user_project = MockUserProject.new([target], package_references: [pkg])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_remove_spm_core_from_app_target(installer)

    assert_equal [ref], target.package_product_dependencies
    assert_equal [pkg], user_project.root_object.package_references
    assert_equal 0, user_project.save_count
  end

  def test_remove_core_drops_orphaned_local_umbrella_package_without_dependency
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :remote)

    pkg, = stale_local_umbrella_link
    pkg.referrers.clear
    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target], package_references: [pkg])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_remove_spm_core_from_app_target(installer)

    assert_empty user_project.root_object.package_references
    assert_equal 1, user_project.save_count
  end

  def test_remove_core_keeps_local_umbrella_link_when_probe_umbrella_active
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0', mode: :umbrella)

    pkg, ref = stale_local_umbrella_link
    target = MockTarget.new(['[CP] Embed Pods Frameworks'], package_product_dependencies: [ref])
    user_project = MockUserProject.new([target], package_references: [pkg])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_remove_spm_core_from_app_target(installer)

    assert_equal [ref], target.package_product_dependencies
    assert_equal [pkg], user_project.root_object.package_references
    assert_equal 0, user_project.save_count
  end

  # ── rnfirebase_fix_spm_archive_signature_collision ──

  def test_signature_collision_fix_noop_when_spm_not_active
    load_firebase_spm

    installer = MockInstaller.new(nil) # would raise if ever touched
    rnfirebase_fix_spm_archive_signature_collision(installer)
    # No error raised => returned early without walking `installer.aggregate_targets`.
  end

  def test_signature_collision_fix_adds_phase_removing_every_known_artifact
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_fix_spm_archive_signature_collision(installer)

    phase = target.shell_script_build_phases.find { |p| p.name == RNFIREBASE_SPM_SIGNATURE_FIX_PHASE_NAME }
    refute_nil phase
    assert_equal '/bin/sh', phase.shell_path
    lines = phase.shell_script.lines.map(&:chomp)
    slices = %w[ios ios-simulator tvos tvos-simulator macos]
    RNFIREBASE_SPM_SIGNATURE_FIX_ARTIFACT_NAMES.each do |artifact_name|
      slices.each do |slice|
        assert_includes lines,
                        "rm -f \"${CONFIGURATION_BUILD_DIR}\"/#{artifact_name}.xcframework-#{slice}.signature"
      end
    end
    assert_equal RNFIREBASE_SPM_SIGNATURE_FIX_ARTIFACT_NAMES.length * slices.length, lines.length
    refute_includes phase.shell_script, '*'
    assert phase.shell_script.end_with?("\n")
    assert_equal 1, user_project.save_count
  end

  def test_signature_collision_fix_rewrites_phase_with_device_only_script_from_older_release
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new(['[CP] Embed Pods Frameworks', RNFIREBASE_SPM_SIGNATURE_FIX_PHASE_NAME])
    old_phase = target.shell_script_build_phases.last
    old_lines = RNFIREBASE_SPM_SIGNATURE_FIX_ARTIFACT_NAMES.map do |name|
      "rm -f \"${CONFIGURATION_BUILD_DIR}\"/#{name}.xcframework-ios.signature"
    end
    old_phase.shell_script = "#{old_lines.join("\n")}\n"
    old_phase.shell_path = '/bin/sh'
    old_phase.always_out_of_date = '1'
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_fix_spm_archive_signature_collision(installer)

    matching = target.shell_script_build_phases.select { |p| p.name == RNFIREBASE_SPM_SIGNATURE_FIX_PHASE_NAME }
    assert_equal [old_phase], matching
    expected_lines = RNFIREBASE_SPM_SIGNATURE_FIX_ARTIFACT_NAMES.product(
      %w[ios ios-simulator tvos tvos-simulator macos]
    ).map do |name, slice|
      "rm -f \"${CONFIGURATION_BUILD_DIR}\"/#{name}.xcframework-#{slice}.signature"
    end
    assert_equal "#{expected_lines.join("\n")}\n", old_phase.shell_script
    assert_equal 1, user_project.save_count
  end

  def test_signature_collision_fix_rewrites_ios_only_phase_to_add_tvos_and_macos_slices
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new(['[CP] Embed Pods Frameworks', RNFIREBASE_SPM_SIGNATURE_FIX_PHASE_NAME])
    old_phase = target.shell_script_build_phases.last
    old_lines = RNFIREBASE_SPM_SIGNATURE_FIX_ARTIFACT_NAMES.product(%w[ios ios-simulator]).map do |name, slice|
      "rm -f \"${CONFIGURATION_BUILD_DIR}\"/#{name}.xcframework-#{slice}.signature"
    end
    old_phase.shell_script = "#{old_lines.join("\n")}\n"
    old_phase.shell_path = '/bin/sh'
    old_phase.always_out_of_date = '1'
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_fix_spm_archive_signature_collision(installer)

    lines = old_phase.shell_script.lines.map(&:chomp)
    assert_includes lines, 'rm -f "${CONFIGURATION_BUILD_DIR}"/FirebaseAnalytics.xcframework-tvos.signature'
    assert_includes lines, 'rm -f "${CONFIGURATION_BUILD_DIR}"/FirebaseAnalytics.xcframework-tvos-simulator.signature'
    assert_includes lines, 'rm -f "${CONFIGURATION_BUILD_DIR}"/FirebaseAnalytics.xcframework-macos.signature'
    assert_equal 1, user_project.save_count
  end

  def test_signature_collision_fix_is_idempotent_across_repeated_pod_installs
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_fix_spm_archive_signature_collision(installer)
    rnfirebase_fix_spm_archive_signature_collision(installer)

    matching = target.shell_script_build_phases.select { |p| p.name == RNFIREBASE_SPM_SIGNATURE_FIX_PHASE_NAME }
    assert_equal 1, matching.length
    # The second, redundant call must not re-save the pbxproj: nothing about
    # the phase actually changed.
    assert_equal 1, user_project.save_count
  end

  # ── rnfirebase_fail_if_spm_static_linkage! ──

  def test_fail_fast_noop_when_spm_not_active
    load_firebase_spm

    installer = MockInstaller.new(nil) # would raise if ever touched
    rnfirebase_fail_if_spm_static_linkage!(installer)
    # No error raised => returned early without walking `installer.aggregate_targets`.
  end

  def test_fail_fast_noop_when_spm_active_and_all_targets_dynamic
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    installer = MockInstaller.new([
                                    MockAggregateTarget.new(nil, name: 'Pods-testing', static_linkage: false)
                                  ])

    rnfirebase_fail_if_spm_static_linkage!(installer)
    # No error raised.
  end

  def test_fail_fast_raises_pod_informative_when_spm_active_and_a_target_is_static
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    installer = MockInstaller.new([
                                    MockAggregateTarget.new(nil, name: 'Pods-testing', static_linkage: true)
                                  ])

    error = assert_raises(Pod::Informative) do
      rnfirebase_fail_if_spm_static_linkage!(installer)
    end
    assert_includes error.message, 'SPM + static linkage is not supported'
    assert_includes error.message, '- `use_frameworks! :linkage => :static` ' \
                                   '(incl. `USE_FRAMEWORKS=static` / Expo `useFrameworks: "static"`): Pods-testing'
    refute_includes error.message, 'no `use_frameworks!`'
    assert_static_linkage_fix_wording(error.message)
  end

  # Remediation wording shared by every static-linkage failure: dynamic
  # linkage only (Podfile line, `USE_FRAMEWORKS=dynamic` env with its
  # every-install caveat, Expo plugin config + prebuild with the generated
  # Podfile.properties.json only for hand-maintained ios/). The SPM opt-out
  # must not be offered here.
  def assert_static_linkage_fix_wording(message)
    assert_includes message, "Fix your Podfile to use dynamic linkage, then run `pod install` again:\n\n  " \
                             "use_frameworks! :linkage => :dynamic\n"
    assert_includes message, 'With the stock template Podfile you can instead run ' \
                             '`USE_FRAMEWORKS=dynamic pod install`, but it must be set for every `pod install` ' \
                             '(including CI) or linkage reverts to static; the Podfile line above is the durable fix.'
    assert_includes message, 'Expo: set `ios.useFrameworks` to `"dynamic"` in the `expo-build-properties` ' \
                             'plugin config, then re-run `npx expo prebuild`'
    assert_includes message, 'Only if you maintain `ios/` by hand (no prebuild), ' \
                             'set `"ios.useFrameworks": "dynamic"` in `ios/Podfile.properties.json`'
    assert_includes message, 'See https://rnfirebase.io/ios-spm'
    refute_includes message, 'RNFirebaseDisableSPM'
    refute_includes message, 'disableSPM'
    refute_includes message, 'Opt out of SPM'
  end

  def test_fail_fast_names_missing_use_frameworks_as_static_libraries
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    # Stock React Native / bare Expo Podfile: no `use_frameworks!` line, so
    # CocoaPods builds every pod as a static library. That is static linkage
    # too, but the message must not only point at a `use_frameworks!` line
    # the user doesn't have.
    installer = MockInstaller.new([
                                    MockAggregateTarget.new(nil, name: 'Pods-testing', uses_frameworks: false)
                                  ])

    error = assert_raises(Pod::Informative) do
      rnfirebase_fail_if_spm_static_linkage!(installer)
    end
    assert_includes error.message,
                    '- no `use_frameworks!` (or `use_frameworks! false`) -- ' \
                    'pods build as static libraries: Pods-testing'
    refute_includes error.message, '- `use_frameworks! :linkage => :static`'
    assert_static_linkage_fix_wording(error.message)
  end

  def test_fail_fast_groups_static_library_and_static_framework_targets
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    installer = MockInstaller.new([
                                    MockAggregateTarget.new(nil, name: 'Pods-app', uses_frameworks: false),
                                    MockAggregateTarget.new(nil, name: 'Pods-ext', static_linkage: true)
                                  ])

    error = assert_raises(Pod::Informative) do
      rnfirebase_fail_if_spm_static_linkage!(installer)
    end
    expected = <<~DETECTED
      Detected static pod linkage:
        - no `use_frameworks!` (or `use_frameworks! false`) -- pods build as static libraries: Pods-app
        - `use_frameworks! :linkage => :static` (incl. `USE_FRAMEWORKS=static` / Expo `useFrameworks: "static"`): Pods-ext
    DETECTED
    assert_includes error.message, expected
  end

  def test_fail_fast_ignores_aggregate_targets_own_always_static_build_type
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    # Regression test for the exact bug that broke every SPM CI job: real
    # CocoaPods' `AggregateTarget#build_as_static?` is `true` unconditionally
    # (it always builds the "Pods-<target>" umbrella target as
    # static_framework/static_library -- see
    # `Installer::Analyzer#generate_aggregate_target`), regardless of the
    # Podfile's `use_frameworks!(:linkage => ...)` choice. A previous version
    # of this check read that method directly and so failed on every single
    # SPM `pod install`, dynamic linkage included. This target simulates
    # dynamic linkage (`static_linkage: false`, i.e. what
    # `target_definition.build_type.static?` reports) and must not raise.
    target = MockAggregateTarget.new(nil, name: 'Pods-testing', static_linkage: false)
    def target.build_as_static?
      true # what the real, always-static aggregate target would report
    end
    installer = MockInstaller.new([target])

    rnfirebase_fail_if_spm_static_linkage!(installer)
    # No error raised: the check must not be fooled by `build_as_static?`.
  end

  def test_fail_fast_lists_every_static_target_by_name
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    installer = MockInstaller.new([
                                    MockAggregateTarget.new(nil, name: 'Pods-testing', static_linkage: true),
                                    MockAggregateTarget.new(nil, name: 'Pods-testingTests', static_linkage: true),
                                    MockAggregateTarget.new(nil, name: 'Pods-dynamic-extension', static_linkage: false)
                                  ])

    error = assert_raises(Pod::Informative) do
      rnfirebase_fail_if_spm_static_linkage!(installer)
    end
    assert_includes error.message, 'Pods-testing, Pods-testingTests'
    refute_includes error.message, 'Pods-dynamic-extension'
  end

  # ── Expo prebuilt RNCore dynamic-linkage repair ──

  def test_restore_expo_prebuilt_dynamic_linkage_noops_when_spm_is_inactive
    load_firebase_spm
    stub_expo_precompiled_modules(enabled: true, linkage: :dynamic)
    target = MockPodTarget.new('RNFBApp', build_type: Pod::BuildType.static_library)

    rnfirebase_restore_dynamic_linkage_after_expo_prebuilt!(
      MockInstaller.new([], pod_targets: [target])
    )

    assert_equal Pod::BuildType.static_library, target.build_type
  end

  def test_restore_expo_prebuilt_dynamic_linkage_noops_outside_expo
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')
    target = MockPodTarget.new('RNFBApp', build_type: Pod::BuildType.static_library)

    rnfirebase_restore_dynamic_linkage_after_expo_prebuilt!(
      MockInstaller.new([], pod_targets: [target])
    )

    assert_equal Pod::BuildType.static_library, target.build_type
  end

  def test_restore_expo_prebuilt_dynamic_linkage_noops_when_prebuilt_modules_are_disabled
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')
    stub_expo_precompiled_modules(enabled: false, linkage: :dynamic)
    target = MockPodTarget.new('RNFBApp', build_type: Pod::BuildType.static_library)

    rnfirebase_restore_dynamic_linkage_after_expo_prebuilt!(
      MockInstaller.new([], pod_targets: [target])
    )

    assert_equal Pod::BuildType.static_library, target.build_type
  end

  def test_restore_expo_prebuilt_dynamic_linkage_preserves_static_podfile_linkage
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')
    stub_expo_precompiled_modules(enabled: true, linkage: :static)
    target = MockPodTarget.new('RNFBApp', build_type: Pod::BuildType.static_library)

    rnfirebase_restore_dynamic_linkage_after_expo_prebuilt!(
      MockInstaller.new([], pod_targets: [target])
    )

    assert_equal Pod::BuildType.static_library, target.build_type
  end

  def test_restore_expo_prebuilt_dynamic_linkage_restores_only_static_library_rnfb_targets
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')
    stub_expo_precompiled_modules(enabled: true, linkage: :dynamic)
    app = MockPodTarget.new('RNFBApp', build_type: Pod::BuildType.static_library)
    messaging = MockPodTarget.new('RNFBMessaging', build_type: Pod::BuildType.static_library)
    already_dynamic = MockPodTarget.new('RNFBAuth', build_type: Pod::BuildType.dynamic_framework)
    explicitly_static = MockPodTarget.new('RNFBStorage', build_type: Pod::BuildType.static_framework)
    react_core = MockPodTarget.new('React-Core', build_type: Pod::BuildType.static_library)
    installer = MockInstaller.new(
      [],
      pod_targets: [app, messaging, already_dynamic, explicitly_static, react_core]
    )

    rnfirebase_restore_dynamic_linkage_after_expo_prebuilt!(installer)
    rnfirebase_restore_dynamic_linkage_after_expo_prebuilt!(installer)

    assert_equal Pod::BuildType.dynamic_framework, app.build_type
    assert_equal Pod::BuildType.dynamic_framework, messaging.build_type
    assert_equal Pod::BuildType.dynamic_framework, already_dynamic.build_type
    assert_equal Pod::BuildType.static_framework, explicitly_static.build_type
    assert_equal Pod::BuildType.static_library, react_core.build_type
    restore_messages = Pod::UI.messages.select { |message| message.include?('RNFBApp, RNFBMessaging') }
    assert_equal 1, restore_messages.length
  end

  # A partial Expo::PrecompiledModules API (enabled? present, linkage absent)
  # must fail closed: the respond_to?(:linkage) guard returns early and leaves
  # every RNFB static target unchanged.
  def test_restore_expo_prebuilt_noop_when_linkage_method_absent
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')
    ensure_expo_module!
    partial = Module.new
    partial.define_singleton_method(:enabled?) { true }
    # Deliberately omit :linkage -- tests the guard in production code.
    Expo.const_set(:PrecompiledModules, partial)

    target = MockPodTarget.new('RNFBApp', build_type: Pod::BuildType.static_library)
    rnfirebase_restore_dynamic_linkage_after_expo_prebuilt!(
      MockInstaller.new([], pod_targets: [target])
    )

    assert_equal Pod::BuildType.static_library, target.build_type
  end

  # ── rnfirebase_ensure_pods_uuid_counter_safe! ──

  def cocoapods_uuid(prefix, index)
    format('%.6s%07X0', prefix, index) # rubocop:disable Style/FormatStringToken -- CocoaPods UUID layout
  end

  def test_ensure_pods_uuid_counter_pads_to_high_water_mark
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    prefix = 'ABCDEF'
    root_uuid = cocoapods_uuid(prefix, 0)
    high_uuid = cocoapods_uuid(prefix, 0x42)
    md5_uuid = 'A' * 32
    project = MockPodsProject.new(
      uuid_prefix: prefix,
      objects_by_uuid: {
        root_uuid => :root,
        high_uuid => :high,
        md5_uuid => :stable_target
      },
      generated_uuids: [],
      available_uuids: ['leftover-md5-style']
    )
    installer = MockInstaller.new([], pods_project: project)
    Pod::UI.messages.clear

    rnfirebase_ensure_pods_uuid_counter_safe!(installer)

    generated = project.instance_variable_get(:@generated_uuids)
    assert_equal 0x43, generated.size
    assert_equal cocoapods_uuid(prefix, 0), generated[0]
    assert_equal cocoapods_uuid(prefix, 0x42), generated[0x42]
    assert_empty project.instance_variable_get(:@available_uuids)
    assert_equal 1, Pod::UI.messages.length
    assert_includes Pod::UI.messages[0], 'past index 66'
  end

  def test_ensure_pods_uuid_counter_noop_for_nil_project
    load_firebase_spm

    installer = MockInstaller.new([], pods_project: nil)
    rnfirebase_ensure_pods_uuid_counter_safe!(installer)
    # No error raised.
  end

  def test_ensure_pods_uuid_counter_ignores_md5_only_objects
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    project = MockPodsProject.new(
      uuid_prefix: 'ABCDEF',
      objects_by_uuid: { ('B' * 32) => :stable_target, ('C' * 32) => :other },
      generated_uuids: ['preexisting'],
      available_uuids: ['available']
    )
    installer = MockInstaller.new([], pods_project: project)
    Pod::UI.messages.clear

    rnfirebase_ensure_pods_uuid_counter_safe!(installer)

    # No CocoaPods-format UUIDs => early return; counter untouched.
    assert_equal ['preexisting'], project.instance_variable_get(:@generated_uuids)
    assert_equal ['available'], project.instance_variable_get(:@available_uuids)
    assert_empty Pod::UI.messages
  end

  def test_ensure_pods_uuid_counter_noop_when_already_high
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    prefix = 'ABCDEF'
    high_uuid = cocoapods_uuid(prefix, 5)
    preexisting = (0..10).map { |i| cocoapods_uuid(prefix, i) }
    project = MockPodsProject.new(
      uuid_prefix: prefix,
      objects_by_uuid: { high_uuid => :obj },
      generated_uuids: preexisting.dup,
      available_uuids: ['stale']
    )
    installer = MockInstaller.new([], pods_project: project)
    Pod::UI.messages.clear

    rnfirebase_ensure_pods_uuid_counter_safe!(installer)

    generated = project.instance_variable_get(:@generated_uuids)
    assert_equal 11, generated.size
    assert_equal preexisting, generated
    assert_empty project.instance_variable_get(:@available_uuids)
    assert_empty Pod::UI.messages
  end

  def test_ensure_pods_uuid_counter_is_silent_when_spm_inactive
    load_firebase_spm
    # SPM not activated -- padding still happens, but no pod-install spam.

    prefix = 'ABCDEF'
    project = MockPodsProject.new(
      uuid_prefix: prefix,
      objects_by_uuid: { cocoapods_uuid(prefix, 3) => :obj },
      generated_uuids: [],
      available_uuids: []
    )
    installer = MockInstaller.new([], pods_project: project)
    Pod::UI.messages.clear

    rnfirebase_ensure_pods_uuid_counter_safe!(installer)

    assert_equal 4, project.instance_variable_get(:@generated_uuids).size
    assert_empty Pod::UI.messages
  end

  # ── rnfirebase_verify_pods_project_uuid_integrity! ──

  def test_verify_pods_uuid_integrity_noop_when_spm_not_active
    load_firebase_spm

    root = MockProjectObject.new(cocoapods_uuid('ABCDEF', 0), isa: 'XCSwiftPackageProductDependency')
    project = MockPodsProject.new(
      uuid_prefix: 'ABCDEF',
      objects_by_uuid: { root.uuid => root },
      root_object: root
    )
    # Would raise if the check ran against this corrupted graph.
    rnfirebase_verify_pods_project_uuid_integrity!(MockInstaller.new([], pods_project: project))
  end

  def test_verify_pods_uuid_integrity_noop_without_pods_project
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    rnfirebase_verify_pods_project_uuid_integrity!(MockInstaller.new([]))
  end

  def test_verify_pods_uuid_integrity_passes_when_root_resolves
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    root = MockProjectObject.new(cocoapods_uuid('ABCDEF', 0), isa: 'PBXProject')
    project = MockPodsProject.new(
      uuid_prefix: 'ABCDEF',
      objects_by_uuid: { root.uuid => root },
      root_object: root
    )

    rnfirebase_verify_pods_project_uuid_integrity!(MockInstaller.new([], pods_project: project))
  end

  def test_verify_pods_uuid_integrity_raises_when_root_uuid_overwritten
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    root_uuid = cocoapods_uuid('ABCDEF', 0)
    root = MockProjectObject.new(root_uuid, isa: 'PBXProject')
    interloper = MockProjectObject.new(root_uuid, isa: 'XCSwiftPackageProductDependency')
    project = MockPodsProject.new(
      uuid_prefix: 'ABCDEF',
      objects_by_uuid: { root_uuid => interloper },
      root_object: root
    )

    error = assert_raises(Pod::Informative) do
      rnfirebase_verify_pods_project_uuid_integrity!(MockInstaller.new([], pods_project: project))
    end
    assert_includes error.message, 'rootObject'
    assert_includes error.message, 'PBXProject'
  end

  # ── rnfirebase_hook_cocoapods_post_install! (patches a stand-in for
  #    Pod::Installer -- there's no real Pod::Installer without a full
  #    CocoaPods environment, so we exercise the aliasing/guard logic
  #    itself against a fake class shaped like it) ──

  def new_fake_cocoapods_installer_class(hook_private: true)
    klass = Class.new do
      attr_reader :original_hook_calls, :original_generate_calls

      def initialize
        @original_hook_calls = 0
        @original_generate_calls = 0
      end

      define_method(:generate_pods_project) do
        @original_generate_calls += 1
        :original_generate_result
      end

      define_method(:run_podfile_post_install_hooks) do
        @original_hook_calls += 1
        :original_result
      end
    end
    klass.send(:private, :generate_pods_project) if hook_private
    klass.send(:private, :run_podfile_post_install_hooks) if hook_private
    klass
  end

  def test_hook_wraps_original_method_and_calls_embed_phase
    load_firebase_spm
    embed_phase_calls = []
    Object.define_method(:rnfirebase_add_spm_embed_phase) { |installer| embed_phase_calls << installer }

    klass = new_fake_cocoapods_installer_class
    rnfirebase_hook_cocoapods_post_install!(klass)
    instance = klass.new

    result = instance.send(:run_podfile_post_install_hooks)

    assert_equal :original_result, result
    assert_equal 1, instance.original_hook_calls
    assert_equal 1, embed_phase_calls.length
    assert_same instance, embed_phase_calls[0]
  end

  def test_hook_preserves_original_method_privacy
    load_firebase_spm

    klass = new_fake_cocoapods_installer_class(hook_private: true)
    rnfirebase_hook_cocoapods_post_install!(klass)

    assert klass.private_method_defined?(:run_podfile_post_install_hooks)
    refute klass.method_defined?(:run_podfile_post_install_hooks)
  end

  def test_hook_is_idempotent_across_repeated_podspec_requires
    load_firebase_spm
    embed_phase_calls = []
    Object.define_method(:rnfirebase_add_spm_embed_phase) { |installer| embed_phase_calls << installer }

    klass = new_fake_cocoapods_installer_class
    rnfirebase_hook_cocoapods_post_install!(klass)
    # Simulates a second RNFB podspec also requiring firebase_spm.rb within
    # the same `pod install` process.
    rnfirebase_hook_cocoapods_post_install!(klass)

    instance = klass.new
    instance.send(:run_podfile_post_install_hooks)

    # A double-patch would otherwise call the original hook / embed phase
    # more than once per install.
    assert_equal 1, instance.original_hook_calls
    assert_equal 1, embed_phase_calls.length
  end

  def test_hook_restores_rnfb_linkage_before_pods_project_generation
    load_firebase_spm
    order = []
    Object.define_method(:rnfirebase_restore_dynamic_linkage_after_expo_prebuilt!) { |*| order << :restore }

    klass = new_fake_cocoapods_installer_class
    klass.send(:define_method, :generate_pods_project) do
      order << :original
      :original_generate_result
    end
    klass.send(:private, :generate_pods_project)
    rnfirebase_hook_cocoapods_post_install!(klass)

    result = klass.new.send(:generate_pods_project)

    assert_equal :original_generate_result, result
    assert_equal %i[restore original], order
  end

  def test_generate_pods_project_hook_is_idempotent_across_repeated_podspec_requires
    load_firebase_spm
    restore_calls = []
    Object.define_method(:rnfirebase_restore_dynamic_linkage_after_expo_prebuilt!) do |installer|
      restore_calls << installer
    end

    klass = new_fake_cocoapods_installer_class
    rnfirebase_hook_cocoapods_post_install!(klass)
    rnfirebase_hook_cocoapods_post_install!(klass)
    instance = klass.new

    result = instance.send(:generate_pods_project)

    assert_equal :original_generate_result, result
    assert_equal 1, instance.original_generate_calls
    assert_equal [instance], restore_calls
  end

  def test_hook_warns_once_when_generate_pods_project_is_unavailable_for_expo
    load_firebase_spm
    stub_expo_precompiled_modules(enabled: true, linkage: :dynamic)
    klass = new_fake_cocoapods_installer_class
    klass.send(:remove_method, :generate_pods_project)

    rnfirebase_hook_cocoapods_post_install!(klass)
    rnfirebase_hook_cocoapods_post_install!(klass)
    instance = klass.new

    result = instance.send(:run_podfile_post_install_hooks)

    assert_equal :original_result, result
    assert_equal 1, instance.original_hook_calls
    warnings = Pod::UI.warnings.select { |warning| warning.include?('generate_pods_project') }
    assert_equal 1, warnings.length
    assert_includes warnings[0], 'Expo prebuilt RNFB dynamic-linkage restoration was not hooked'
  end

  def test_hook_does_not_warn_when_generate_pods_project_is_unavailable_and_expo_prebuilt_is_disabled
    load_firebase_spm
    stub_expo_precompiled_modules(enabled: false, linkage: :dynamic)
    klass = new_fake_cocoapods_installer_class
    klass.send(:remove_method, :generate_pods_project)

    rnfirebase_hook_cocoapods_post_install!(klass)

    refute(Pod::UI.warnings.any? { |warning| warning.include?('generate_pods_project') })
  end

  def test_hook_does_not_warn_when_generate_pods_project_is_unavailable_outside_expo
    load_firebase_spm
    klass = new_fake_cocoapods_installer_class
    klass.send(:remove_method, :generate_pods_project)

    rnfirebase_hook_cocoapods_post_install!(klass)

    refute(Pod::UI.warnings.any? { |warning| warning.include?('generate_pods_project') })
  end

  def test_hook_does_not_warn_when_expo_precompiled_enabled_api_is_unavailable
    load_firebase_spm
    ensure_expo_module!
    Expo.const_set(:PrecompiledModules, Module.new)
    klass = new_fake_cocoapods_installer_class
    klass.send(:remove_method, :generate_pods_project)

    rnfirebase_hook_cocoapods_post_install!(klass)

    refute(Pod::UI.warnings.any? { |warning| warning.include?('generate_pods_project') })
  end

  # The generate_pods_project wrapper must not call the original generate method
  # after a restore failure: it must warn with a directed message identifying
  # Expo prebuilt dynamic-linkage restoration and re-raise the original error.
  def test_generate_pods_project_hook_warns_and_reraises_on_restore_failure
    load_firebase_spm
    boom = RuntimeError.new('restore boom')
    Object.define_method(:rnfirebase_restore_dynamic_linkage_after_expo_prebuilt!) { |*| raise boom }
    Pod::UI.warnings.clear

    klass = new_fake_cocoapods_installer_class
    rnfirebase_hook_cocoapods_post_install!(klass)
    instance = klass.new

    raised = assert_raises(RuntimeError) { instance.send(:generate_pods_project) }
    assert_same boom, raised
    assert_equal 0, instance.original_generate_calls
    assert_equal 1, Pod::UI.warnings.length
    assert_includes Pod::UI.warnings[0], 'Expo prebuilt RNFB dynamic-linkage restoration'
    assert_includes Pod::UI.warnings[0], 'restore boom'
  end

  # When Expo::PrecompiledModules responds to both enabled? and linkage but
  # linkage has the wrong arity (signature drift), the generate_pods_project
  # wrapper must emit the directed restore warning with the error detail and
  # re-raise the ArgumentError without calling the original generate method.
  def test_generate_pods_project_warns_and_reraises_on_linkage_arity_drift
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')
    ensure_expo_module!
    drift_mod = Module.new
    drift_mod.define_singleton_method(:enabled?) { true }
    # Zero-arity linkage: calling it as linkage(installer) raises ArgumentError.
    drift_mod.define_singleton_method(:linkage) { :wrong_arity }
    Expo.const_set(:PrecompiledModules, drift_mod)

    klass = new_fake_cocoapods_installer_class
    rnfirebase_hook_cocoapods_post_install!(klass)
    instance = klass.new
    Pod::UI.warnings.clear

    raised = assert_raises(ArgumentError) { instance.send(:generate_pods_project) }
    assert_equal 0, instance.original_generate_calls
    assert_equal 1, Pod::UI.warnings.length
    assert_includes Pod::UI.warnings[0], 'Expo prebuilt RNFB dynamic-linkage restoration'
    assert_includes Pod::UI.warnings[0], raised.message
  end

  def test_hook_swallows_embed_phase_errors_without_breaking_original_hook
    load_firebase_spm
    Object.define_method(:rnfirebase_add_spm_embed_phase) { |*| raise 'boom' }

    klass = new_fake_cocoapods_installer_class
    rnfirebase_hook_cocoapods_post_install!(klass)
    instance = klass.new

    result = instance.send(:run_podfile_post_install_hooks)

    # CocoaPods' own post-install behavior must still complete normally --
    # a bug in our embed-phase logic must not break `pod install` itself.
    assert_equal :original_result, result
    assert_equal 1, instance.original_hook_calls
  end

  def test_hook_warns_and_noops_when_hook_method_does_not_exist
    load_firebase_spm
    klass = Class.new # no run_podfile_post_install_hooks at all
    Pod::UI.warnings.clear

    # Must not raise -- guards against a future CocoaPods release renaming
    # or removing the method -- but must warn loudly instead of silently
    # no-opping, since a consumer app would otherwise crash at launch with
    # no diagnostic pointing back at this file.
    rnfirebase_hook_cocoapods_post_install!(klass)

    refute klass.method_defined?(:rnfirebase_original_run_podfile_post_install_hooks)
    refute klass.private_method_defined?(:rnfirebase_original_run_podfile_post_install_hooks)
    assert_equal 1, Pod::UI.warnings.length
    assert_includes Pod::UI.warnings[0], 'run_podfile_post_install_hooks'
    assert_includes Pod::UI.warnings[0], 'rnfirebase_add_spm_embed_phase(installer)'
    assert_includes Pod::UI.warnings[0], 'post_integrate'
  end

  def test_hook_raises_and_skips_original_hook_when_spm_static_linkage_detected
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    klass = new_fake_cocoapods_installer_class
    klass.send(:attr_reader, :aggregate_targets)
    klass.send(:define_method, :initialize) do
      @original_hook_calls = 0
      @aggregate_targets = [MockAggregateTarget.new(nil, name: 'Pods-testing', static_linkage: true)]
    end
    rnfirebase_hook_cocoapods_post_install!(klass)
    instance = klass.new

    assert_raises(Pod::Informative) { instance.send(:run_podfile_post_install_hooks) }
    # The known-broken combination must abort before CocoaPods' own
    # post-install behavior (and the rest of our best-effort hooks) run.
    assert_equal 0, instance.original_hook_calls
  end

  def test_hook_warns_and_noops_when_installer_class_is_nil
    load_firebase_spm
    # Mirrors production when Pod::Installer isn't defined -- e.g. outside
    # of a real CocoaPods environment, as in this test suite. Clear the
    # warning `load_firebase_spm` itself just generated (it calls
    # `rnfirebase_hook_cocoapods_post_install!` with no args at the bottom
    # of the file, which resolves to this exact nil case in this process),
    # so the assertions below only see the explicit call under test.
    Pod::UI.warnings.clear

    rnfirebase_hook_cocoapods_post_install!(nil)

    assert_equal 1, Pod::UI.warnings.length
    assert_includes Pod::UI.warnings[0], 'Pod::Installer'
    assert_includes Pod::UI.warnings[0], 'rnfirebase_add_spm_embed_phase(installer)'
    assert_includes Pod::UI.warnings[0], 'post_integrate'
  end

  def test_hook_does_not_warn_when_already_hooked
    # The "already hooked" guard is idempotency-only, not a failure signal:
    # it's the expected, normal path whenever this file gets `require`d (or
    # `load`ed, as in every test here) more than once against the same
    # installer class within one `pod install` process -- see
    # `test_hook_is_idempotent_across_repeated_podspec_requires` above. That
    # happens on every real multi-podspec RNFB install, so warning here
    # would spam `pod install` output for entirely normal behavior. No test
    # asserts a warning for this guard; this test documents and locks in
    # that silence instead.
    load_firebase_spm

    klass = new_fake_cocoapods_installer_class
    rnfirebase_hook_cocoapods_post_install!(klass)
    Pod::UI.warnings.clear

    rnfirebase_hook_cocoapods_post_install!(klass)

    assert_empty Pod::UI.warnings
  end

  # Current CocoaPods: `run_podfile_post_integrate_hooks` exists and is what
  # actually runs after `integrate_user_project` writes `[CP] Embed Pods
  # Frameworks`. User-project SPM helpers must not run from post_install or
  # Expo CNG `--clean` (no CP phase yet) silently skips the app target.
  def new_fake_cocoapods_installer_class_with_post_integrate
    klass = Class.new do
      attr_reader :original_hook_calls, :original_integrate_calls, :original_generate_calls

      def initialize
        @original_hook_calls = 0
        @original_integrate_calls = 0
        @original_generate_calls = 0
      end

      define_method(:generate_pods_project) do
        @original_generate_calls += 1
        :original_generate_result
      end

      define_method(:run_podfile_post_install_hooks) do
        @original_hook_calls += 1
        :original_result
      end

      define_method(:run_podfile_post_integrate_hooks) do
        @original_integrate_calls += 1
        :integrate_result
      end
    end
    klass.send(:private, :generate_pods_project)
    klass.send(:private, :run_podfile_post_install_hooks)
    klass.send(:private, :run_podfile_post_integrate_hooks)
    klass
  end

  def test_hook_defers_user_project_helpers_to_post_integrate_when_available
    load_firebase_spm
    user_hook_calls = []
    Object.define_method(:rnfirebase_run_spm_user_project_hooks) { |installer| user_hook_calls << installer }

    klass = new_fake_cocoapods_installer_class_with_post_integrate
    rnfirebase_hook_cocoapods_post_install!(klass)
    instance = klass.new

    instance.send(:run_podfile_post_install_hooks)
    assert_equal 1, instance.original_hook_calls
    assert_empty user_hook_calls

    result = instance.send(:run_podfile_post_integrate_hooks)
    assert_equal :integrate_result, result
    assert_equal 1, instance.original_integrate_calls
    assert_equal 1, user_hook_calls.length
    assert_same instance, user_hook_calls[0]
  end

  def test_hook_with_post_integrate_is_idempotent_across_repeated_podspec_requires
    load_firebase_spm
    user_hook_calls = []
    Object.define_method(:rnfirebase_run_spm_user_project_hooks) { |installer| user_hook_calls << installer }

    klass = new_fake_cocoapods_installer_class_with_post_integrate
    rnfirebase_hook_cocoapods_post_install!(klass)
    rnfirebase_hook_cocoapods_post_install!(klass)
    instance = klass.new

    instance.send(:run_podfile_post_install_hooks)
    instance.send(:run_podfile_post_integrate_hooks)

    assert_equal 1, instance.original_hook_calls
    assert_equal 1, instance.original_integrate_calls
    assert_equal 1, user_hook_calls.length
  end

  # Expo CNG `prebuild --clean` graph: at post_install the app target has no
  # `[CP] Embed Pods Frameworks` yet, so add_core / embed no-op. After
  # integrate adds that phase, post_integrate must attach FirebaseCore.
  def test_expo_clean_prebuild_attaches_firebase_core_on_post_integrate
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new([]) # no CP embed yet -- Expo template / pre-integrate
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    klass = new_fake_cocoapods_installer_class_with_post_integrate
    klass.send(:attr_accessor, :aggregate_targets)
    klass.send(:define_method, :pods_project) { nil }
    rnfirebase_hook_cocoapods_post_install!(klass)
    instance = klass.new
    instance.aggregate_targets = installer.aggregate_targets

    instance.send(:run_podfile_post_install_hooks)
    assert_empty target.package_product_dependencies
    assert_equal 0, user_project.save_count
    refute(target.shell_script_build_phases.any? { |phase| phase.name == RNFIREBASE_SPM_EMBED_PHASE_NAME })

    # CocoaPods UserProjectIntegrator adds the CP embed phase, then
    # run_podfile_post_integrate_hooks.
    target.shell_script_build_phases << MockPhase.new('[CP] Embed Pods Frameworks')
    instance.send(:run_podfile_post_integrate_hooks)

    assert_equal 1, target.package_product_dependencies.length
    assert_equal 'FirebaseCore', target.package_product_dependencies[0].product_name
    assert_equal 1, target.frameworks_build_phase.files.length
    assert(target.shell_script_build_phases.any? { |phase| phase.name == RNFIREBASE_SPM_EMBED_PHASE_NAME })
    assert user_project.save_count >= 1
  end

  def test_run_spm_user_project_hooks_swallows_embed_errors_then_verifies
    load_firebase_spm
    Object.define_method(:rnfirebase_add_spm_embed_phase) { |*| raise 'boom' }

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])
    RNFirebaseSPM.activate!('12.10.0')
    Pod::UI.warnings.clear

    error = assert_raises(Pod::Informative) do
      rnfirebase_run_spm_user_project_hooks(installer)
    end
    assert_includes error.message, 'Failed to add the Firebase SPM embed build phase'
    assert_equal 1, Pod::UI.warnings.length
    assert_includes Pod::UI.warnings[0], 'embed Firebase SPM frameworks'
    assert_includes Pod::UI.warnings[0], 'post_integrate'
  end

  def test_run_spm_user_project_hooks_warns_on_add_core_failure
    load_firebase_spm
    Object.define_method(:rnfirebase_add_spm_core_to_app_target) { |*| raise 'core boom' }

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])
    RNFirebaseSPM.activate!('12.10.0')
    Pod::UI.warnings.clear

    rnfirebase_run_spm_user_project_hooks(installer)

    core_warn = Pod::UI.warnings.find { |warning| warning.include?('link FirebaseCore') }
    refute_nil core_warn
    assert_includes core_warn, 'core boom'
    assert_includes core_warn, 'post_integrate'
    assert_includes core_warn, 'rnfirebase_add_spm_core_to_app_target(installer)'
  end

  def test_run_spm_user_project_hooks_warns_on_build_settings_failure
    load_firebase_spm
    Object.define_method(:rnfirebase_apply_spm_build_settings) { |*| raise 'settings boom' }

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])
    RNFirebaseSPM.activate!('12.10.0')
    Pod::UI.warnings.clear

    rnfirebase_run_spm_user_project_hooks(installer)

    settings_warn = Pod::UI.warnings.find { |warning| warning.include?('apply Firebase SPM build settings') }
    refute_nil settings_warn
    assert_includes settings_warn, 'settings boom'
    assert_includes settings_warn, 'post_integrate'
    assert_includes settings_warn, 'rnfirebase_apply_spm_build_settings(installer)'
  end

  # ── rnfirebase_verify_spm_embed_phase_applied! ──

  def test_verify_embed_phase_noop_when_spm_not_active
    load_firebase_spm

    installer = MockInstaller.new(nil) # would raise if ever touched
    rnfirebase_verify_spm_embed_phase_applied!(installer)
    # No error raised => returned early without walking `installer.aggregate_targets`.
  end

  def test_verify_embed_phase_noop_without_cp_embed_pods_frameworks_phase
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    # No `'[CP] Embed Pods Frameworks'` phase => this target never needed
    # the RNFB embed phase in the first place, so its absence isn't a failure.
    target = MockTarget.new(['[CP] Some Other Phase'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    rnfirebase_verify_spm_embed_phase_applied!(installer)
    # No error raised.
  end

  def test_verify_embed_phase_noop_when_phase_present
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    target = MockTarget.new(['[CP] Embed Pods Frameworks'])
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])
    rnfirebase_add_spm_embed_phase(installer)

    rnfirebase_verify_spm_embed_phase_applied!(installer)
    # No error raised: the phase rnfirebase_add_spm_embed_phase just added
    # satisfies the check.
  end

  def test_verify_embed_phase_raises_pod_informative_when_phase_missing_on_target_that_needs_it
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    # Simulates `rnfirebase_add_spm_embed_phase` having silently failed to
    # add its phase to a target that has `'[CP] Embed Pods Frameworks'` --
    # i.e. the exact load-bearing failure this function exists to catch.
    target = MockTarget.new(['[CP] Embed Pods Frameworks'], name: 'testing')
    user_project = MockUserProject.new([target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    error = assert_raises(Pod::Informative) do
      rnfirebase_verify_spm_embed_phase_applied!(installer)
    end
    assert_includes error.message, 'Failed to add the Firebase SPM embed build phase'
    assert_includes error.message, 'testing'
    assert_includes error.message, 'rnfirebase_add_spm_embed_phase(installer)'
    assert_includes error.message, 'post_integrate'
  end

  def test_verify_embed_phase_lists_every_missing_target_by_name
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    missing_target = MockTarget.new(['[CP] Embed Pods Frameworks'], name: 'missing-target')
    present_target = MockTarget.new(['[CP] Embed Pods Frameworks'], name: 'present-target')
    present_target.new_shell_script_build_phase(RNFIREBASE_SPM_EMBED_PHASE_NAME)
    unrelated_target = MockTarget.new(['[CP] Some Other Phase'], name: 'unrelated-target')
    user_project = MockUserProject.new([missing_target, present_target, unrelated_target])
    installer = MockInstaller.new([MockAggregateTarget.new(user_project)])

    error = assert_raises(Pod::Informative) do
      rnfirebase_verify_spm_embed_phase_applied!(installer)
    end
    assert_includes error.message, 'missing-target'
    refute_includes error.message, 'present-target'
    refute_includes error.message, 'unrelated-target'
  end

  # ── rnfirebase_hook_cocoapods_post_install! calling
  #    rnfirebase_verify_spm_embed_phase_applied! ──

  def test_hook_raises_when_embed_phase_did_not_actually_apply
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')
    # Stub out the real embed-phase logic so it does nothing, simulating the
    # silent-failure scenario `rnfirebase_verify_spm_embed_phase_applied!` guards
    # against (e.g. a future Xcodeproj/Xcode-project shape it doesn't handle).
    Object.define_method(:rnfirebase_add_spm_embed_phase) { |*| nil }

    klass = new_fake_cocoapods_installer_class
    klass.send(:attr_reader, :aggregate_targets)
    target = MockTarget.new(['[CP] Embed Pods Frameworks'], name: 'testing')
    user_project = MockUserProject.new([target])
    klass.send(:define_method, :initialize) do
      @original_hook_calls = 0
      @aggregate_targets = [MockAggregateTarget.new(user_project)]
    end
    rnfirebase_hook_cocoapods_post_install!(klass)
    instance = klass.new

    assert_raises(Pod::Informative) { instance.send(:run_podfile_post_install_hooks) }
    # Unlike the softer, rescued checks further down the same hook, the
    # original CocoaPods post-install behavior has already run by this
    # point (this check is deliberately not skippable the way a static
    # linkage failure aborts before it) -- but the failure must still
    # surface as a hard `pod install` failure, not a warning.
    assert_equal 1, instance.original_hook_calls
  end

  def test_hook_does_not_raise_when_embed_phase_applied_correctly
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')

    klass = new_fake_cocoapods_installer_class
    klass.send(:attr_reader, :aggregate_targets)
    target = MockTarget.new(['[CP] Embed Pods Frameworks'], name: 'testing')
    user_project = MockUserProject.new([target])
    klass.send(:define_method, :initialize) do
      @original_hook_calls = 0
      @aggregate_targets = [MockAggregateTarget.new(user_project)]
    end
    rnfirebase_hook_cocoapods_post_install!(klass)
    instance = klass.new

    result = instance.send(:run_podfile_post_install_hooks)

    assert_equal :original_result, result
    refute_nil(target.shell_script_build_phases.find { |p| p.name == RNFIREBASE_SPM_EMBED_PHASE_NAME })
  end

  def test_hook_calls_uuid_ensure_before_original_post_install
    load_firebase_spm
    order = []
    Object.define_method(:rnfirebase_ensure_pods_uuid_counter_safe!) { |*| order << :ensure }
    Object.define_method(:rnfirebase_verify_pods_project_uuid_integrity!) { |*| order << :verify }
    Object.define_method(:rnfirebase_add_spm_embed_phase) { |*| nil }

    klass = Class.new do
      def initialize
        @original_hook_calls = 0
      end
    end
    klass.send(:define_method, :run_podfile_post_install_hooks) do
      order << :original
      :original_result
    end
    klass.send(:private, :run_podfile_post_install_hooks)

    rnfirebase_hook_cocoapods_post_install!(klass)
    result = klass.new.send(:run_podfile_post_install_hooks)

    assert_equal :original_result, result
    assert_equal %i[ensure original verify], order
  end

  def test_hook_raises_when_pods_uuid_integrity_fails_after_post_install
    load_firebase_spm
    RNFirebaseSPM.activate!('12.10.0')
    Object.define_method(:rnfirebase_add_spm_embed_phase) { |*| nil }

    root_uuid = cocoapods_uuid('ABCDEF', 0)
    root = MockProjectObject.new(root_uuid, isa: 'PBXProject')
    interloper = MockProjectObject.new(root_uuid, isa: 'XCSwiftPackageProductDependency')
    project = MockPodsProject.new(
      uuid_prefix: 'ABCDEF',
      objects_by_uuid: {
        root_uuid => root,
        cocoapods_uuid('ABCDEF', 1) => :other
      },
      generated_uuids: [root_uuid, cocoapods_uuid('ABCDEF', 1)],
      available_uuids: [],
      root_object: root
    )

    klass = Class.new do
      attr_reader :original_hook_calls, :pods_project, :aggregate_targets

      define_method(:initialize) do
        @original_hook_calls = 0
        @aggregate_targets = []
        @pods_project = project
      end

      define_method(:run_podfile_post_install_hooks) do
        @original_hook_calls += 1
        # Simulate RN SPM overwriting rootObject during original post_install.
        @pods_project.objects_by_uuid[root_uuid] = interloper
        :original_result
      end
    end
    klass.send(:private, :run_podfile_post_install_hooks)

    rnfirebase_hook_cocoapods_post_install!(klass)
    instance = klass.new

    assert_raises(Pod::Informative) { instance.send(:run_podfile_post_install_hooks) }
    assert_equal 1, instance.original_hook_calls
  end

  # Soft-fail warn paths inside the hooked post-install method / outer install rescue.
  def stub_hook_soft_helpers!
    Object.define_method(:rnfirebase_fail_if_spm_static_linkage!) { |*| nil }
    Object.define_method(:rnfirebase_ensure_pods_uuid_counter_safe!) { |*| nil }
    Object.define_method(:rnfirebase_verify_pods_project_uuid_integrity!) { |*| nil }
    Object.define_method(:rnfirebase_add_spm_embed_phase) { |*| nil }
    Object.define_method(:rnfirebase_verify_spm_embed_phase_applied!) { |*| nil }
    Object.define_method(:rnfirebase_add_spm_core_to_app_target) { |*| nil }
    Object.define_method(:rnfirebase_remove_spm_core_from_app_target) { |*| nil }
    Object.define_method(:rnfirebase_fix_spm_archive_signature_collision) { |*| nil }
    Object.define_method(:rnfirebase_apply_spm_build_settings) { |*| nil }
    Object.define_method(:rnfirebase_sync_probe_swift_condition_on_app_targets) { |*| nil }
  end

  def test_hook_warns_when_add_spm_core_raises
    load_firebase_spm
    stub_hook_soft_helpers!
    Object.define_method(:rnfirebase_add_spm_core_to_app_target) { |*| raise 'core boom' }

    klass = new_fake_cocoapods_installer_class
    rnfirebase_hook_cocoapods_post_install!(klass)
    Pod::UI.warnings.clear

    result = klass.new.send(:run_podfile_post_install_hooks)

    assert_equal :original_result, result
    assert_equal 1, Pod::UI.warnings.length
    assert_includes Pod::UI.warnings[0], "Couldn't link FirebaseCore into the app target"
    assert_includes Pod::UI.warnings[0], 'core boom'
  end

  def test_hook_warns_when_archive_signature_fix_raises
    load_firebase_spm
    stub_hook_soft_helpers!
    Object.define_method(:rnfirebase_fix_spm_archive_signature_collision) { |*| raise 'sig boom' }

    klass = new_fake_cocoapods_installer_class
    rnfirebase_hook_cocoapods_post_install!(klass)
    Pod::UI.warnings.clear

    result = klass.new.send(:run_podfile_post_install_hooks)

    assert_equal :original_result, result
    assert_equal 1, Pod::UI.warnings.length
    assert_includes Pod::UI.warnings[0], 'Couldn\'t add the Firebase/Google SPM binary'
    assert_includes Pod::UI.warnings[0], 'sig boom'
    assert_includes Pod::UI.warnings[0], '...xcframework-<slice>.signature'
    assert_includes Pod::UI.warnings[0], '`ios`, `ios-simulator`, `tvos`, `tvos-simulator` or `macos`'
    assert_includes Pod::UI.warnings[0], 'rm -f "${CONFIGURATION_BUILD_DIR}"/<TheFileNameFromTheErrorMessage>'
  end

  def test_hook_warns_when_outer_hook_install_raises
    load_firebase_spm
    klass = new_fake_cocoapods_installer_class
    def klass.class_eval(*)
      raise 'install boom'
    end
    Pod::UI.warnings.clear

    rnfirebase_hook_cocoapods_post_install!(klass)

    assert_equal 1, Pod::UI.warnings.length
    assert_includes Pod::UI.warnings[0], "Couldn't hook CocoaPods to auto-embed Firebase SPM"
    assert_includes Pod::UI.warnings[0], 'install boom'
    assert_includes Pod::UI.warnings[0], 'post_integrate'
  end
end

# rubocop:enable Metrics, Style/Documentation, Style/OneClassPerFile, Style/GlobalVars, Naming/MethodName
