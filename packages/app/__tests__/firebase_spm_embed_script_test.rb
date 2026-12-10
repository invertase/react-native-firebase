# frozen_string_literal: true

# rubocop:disable Metrics, Style/Documentation
# Opt-in suite that exercises the bash body of `rnfirebase_spm_embed_script`
# (`embed_frameworks_from`) against real Mach-O frameworks built with
# `clang`/`ar`. Companion to firebase_spm_test.rb (which only asserts on the
# pbxproj wiring that installs the phase) — this file is what catches
# Archive-embed regressions like #9154 (static CocoaPods frameworks copied
# into the app bundle).
#
# Deliberately opt-in: skips cleanly (does not fail, does not define any
# tests) off macOS or when `clang`/`ar`/`file` aren't on PATH, so it's always
# safe to run unconditionally in CI. Wired into the iOS E2E job in
# tests_e2e_ios.yml (debug+spm matrix cell, before Pod Install); no
# cocoapods/xcodeproj gems needed.

RNFIREBASE_SPM_EMBED_SCRIPT_TOOLS_AVAILABLE = begin
  require 'rbconfig'
  host_os = RbConfig::CONFIG['host_os'].to_s
  tools_ok = %w[clang ar file].all? do |tool|
    system("command -v #{tool} >/dev/null 2>&1")
  end
  host_os.include?('darwin') && tools_ok
end

unless RNFIREBASE_SPM_EMBED_SCRIPT_TOOLS_AVAILABLE
  puts '[firebase_spm_embed_script_test] Skipping: macOS with clang/ar/file ' \
       'is required to build and classify Mach-O framework fixtures. This is ' \
       'expected outside of the tests_e2e_ios.yml CI job -- see the header ' \
       'comment in this file.'
end

if RNFIREBASE_SPM_EMBED_SCRIPT_TOOLS_AVAILABLE
  require 'minitest/autorun'
  require 'tmpdir'
  require 'fileutils'
  require 'open3'

  load File.join(__dir__, '..', 'firebase_spm.rb')

  class FirebaseSpmEmbedScriptTest < Minitest::Test
    def test_embeds_single_arch_dynamic_framework
      Dir.mktmpdir('rnfb-spm-embed-') do |root|
        source_dir = File.join(root, 'source')
        dest_dir = File.join(root, 'Frameworks')
        FileUtils.mkdir_p(source_dir)
        FileUtils.mkdir_p(dest_dir)

        build_dynamic_framework(File.join(source_dir, 'DynamicSingle.framework'), 'DynamicSingle')

        run_embed_frameworks_from!(source_dir, dest_dir)

        dest_binary = File.join(dest_dir, 'DynamicSingle.framework', 'DynamicSingle')
        assert File.file?(dest_binary),
               'single-arch dynamic framework must be embedded into Frameworks/'
        assert_match(/dynamically linked/, `file -b "#{dest_binary}"`)
      end
    end

    def test_skips_static_ar_archive_framework
      Dir.mktmpdir('rnfb-spm-embed-') do |root|
        source_dir = File.join(root, 'source')
        dest_dir = File.join(root, 'Frameworks')
        FileUtils.mkdir_p(source_dir)
        FileUtils.mkdir_p(dest_dir)

        build_static_framework(File.join(source_dir, 'StaticPod.framework'), 'StaticPod')

        stdout, _stderr = run_embed_frameworks_from!(source_dir, dest_dir)

        dest_framework = File.join(dest_dir, 'StaticPod.framework')
        refute File.exist?(dest_framework),
               'static ar-archive framework must NOT be embedded (GitHub #9154); ' \
               'App Store rejects "Invalid bundle structure ... binary file is not permitted"'
        assert_includes stdout,
                        'Skipping StaticPod.framework: binary missing or not dynamically linked',
                        'Archive build logs must explain why a static framework was not embedded'
      end
    end

    def test_embeds_fat_universal_dynamic_framework
      Dir.mktmpdir('rnfb-spm-embed-') do |root|
        source_dir = File.join(root, 'source')
        dest_dir = File.join(root, 'Frameworks')
        FileUtils.mkdir_p(source_dir)
        FileUtils.mkdir_p(dest_dir)

        build_fat_dynamic_framework(File.join(source_dir, 'FatDynamic.framework'), 'FatDynamic')

        run_embed_frameworks_from!(source_dir, dest_dir)

        dest_binary = File.join(dest_dir, 'FatDynamic.framework', 'FatDynamic')
        assert File.file?(dest_binary),
               'fat/universal dynamic framework must still be embedded'
        file_out = `file -b "#{dest_binary}"`
        assert_match(/dynamically linked/, file_out)
        assert_match(/x86_64/, file_out)
        assert_match(/arm64/, file_out)
      end
    end

    def test_classifier_does_not_pipe_multiline_file_output_into_grep_q
      script = rnfirebase_spm_embed_script

      assert_includes script, 'file_description="$(file -b "${framework}/${binary_name}")"'
      assert_includes script, '[[ "${file_description}" != *"dynamically linked"* ]]'
      refute_match(/^\s*file -b .*?\|\s*grep -q/, script)
    end

    def test_leaves_existing_destination_framework_untouched
      Dir.mktmpdir('rnfb-spm-embed-') do |root|
        source_dir = File.join(root, 'source')
        dest_dir = File.join(root, 'Frameworks')
        FileUtils.mkdir_p(source_dir)

        build_dynamic_framework(File.join(source_dir, 'AlreadyThere.framework'), 'AlreadyThere')

        dest_framework = File.join(dest_dir, 'AlreadyThere.framework')
        FileUtils.mkdir_p(dest_framework)
        marker_path = File.join(dest_framework, 'AlreadyThere')
        marker_contents = "pre-existing-destination-marker-#{Process.pid}"
        File.write(marker_path, marker_contents)

        run_embed_frameworks_from!(source_dir, dest_dir)

        assert_equal marker_contents, File.read(marker_path),
                     'pre-existing destination framework must be left untouched ' \
                     '(locks in the [ -e destination ] dedupe guard)'
      end
    end

    def test_signs_existing_unsigned_destination_framework_when_signing_enabled
      Dir.mktmpdir('rnfb-spm-embed-') do |root|
        source_dir = File.join(root, 'source')
        dest_dir = File.join(root, 'Frameworks')
        FileUtils.mkdir_p(source_dir)

        build_dynamic_framework(File.join(source_dir, 'AlreadyThere.framework'), 'AlreadyThere')
        dest_framework = File.join(dest_dir, 'AlreadyThere.framework')
        build_dynamic_framework(dest_framework, 'AlreadyThere')
        remove_signature!(File.join(dest_framework, 'AlreadyThere'))
        refute codesign_valid?(dest_framework), 'fixture destination must start unsigned'

        run_embed_frameworks_from!(source_dir, dest_dir, signing_env)

        assert codesign_valid?(dest_framework),
               'an existing destination framework must still be signed when signing is enabled (GitHub #9443); ' \
               'device install fails with "No code signature found" otherwise'
      end
    end

    def test_does_not_sign_existing_destination_framework_when_signing_not_allowed
      Dir.mktmpdir('rnfb-spm-embed-') do |root|
        source_dir = File.join(root, 'source')
        dest_dir = File.join(root, 'Frameworks')
        FileUtils.mkdir_p(source_dir)

        build_dynamic_framework(File.join(source_dir, 'AlreadyThere.framework'), 'AlreadyThere')
        dest_framework = File.join(dest_dir, 'AlreadyThere.framework')
        build_dynamic_framework(dest_framework, 'AlreadyThere')
        remove_signature!(File.join(dest_framework, 'AlreadyThere'))

        run_embed_frameworks_from!(source_dir, dest_dir, signing_env.merge('CODE_SIGNING_ALLOWED' => 'NO'))

        refute codesign_valid?(dest_framework),
               'CODE_SIGNING_ALLOWED=NO must leave an existing destination unsigned'
      end
    end

    def test_does_not_sign_existing_destination_when_source_is_static
      Dir.mktmpdir('rnfb-spm-embed-') do |root|
        source_dir = File.join(root, 'source')
        dest_dir = File.join(root, 'Frameworks')
        FileUtils.mkdir_p(source_dir)

        build_static_framework(File.join(source_dir, 'StaticPod.framework'), 'StaticPod')
        dest_framework = File.join(dest_dir, 'StaticPod.framework')
        FileUtils.mkdir_p(dest_framework)
        marker_path = File.join(dest_framework, 'StaticPod')
        File.write(marker_path, 'pre-existing-static-marker')

        stdout, _stderr = run_embed_frameworks_from!(source_dir, dest_dir, signing_env)

        assert_includes stdout, 'Skipping StaticPod.framework: binary missing or not dynamically linked'
        assert_equal 'pre-existing-static-marker', File.read(marker_path),
                     'static frameworks must never be overwritten, even when the destination exists'
        # codesign succeeds on a non-Mach-O bundle and only adds _CodeSignature/, so check for it directly.
        refute File.exist?(File.join(dest_framework, '_CodeSignature')),
               'static frameworks must never reach codesign, even when the destination exists'
      end
    end

    def test_resigns_existing_signed_destination_framework_preserving_identifier
      Dir.mktmpdir('rnfb-spm-embed-') do |root|
        source_dir = File.join(root, 'source')
        dest_dir = File.join(root, 'Frameworks')
        FileUtils.mkdir_p(source_dir)

        build_dynamic_framework(File.join(source_dir, 'AlreadySigned.framework'), 'AlreadySigned')
        dest_framework = File.join(dest_dir, 'AlreadySigned.framework')
        build_dynamic_framework(dest_framework, 'AlreadySigned')
        ok = system('/usr/bin/codesign', '--force', '--sign', '-', '-i', 'com.example.custom', dest_framework,
                    out: File::NULL, err: File::NULL)
        assert ok, 'fixture destination must be pre-signed'

        run_embed_frameworks_from!(source_dir, dest_dir, signing_env)

        assert codesign_valid?(dest_framework),
               'an already-signed destination must still verify after the embed phase re-signs it'
        assert_equal 'com.example.custom', codesign_identifier(dest_framework),
                     're-signing must preserve the existing signing identifier'
      end
    end

    def test_signs_newly_copied_framework_when_signing_enabled
      Dir.mktmpdir('rnfb-spm-embed-') do |root|
        source_dir = File.join(root, 'source')
        dest_dir = File.join(root, 'Frameworks')
        FileUtils.mkdir_p(source_dir)

        source_framework = File.join(source_dir, 'FreshCopy.framework')
        build_dynamic_framework(source_framework, 'FreshCopy')
        # The arm64 linker ad-hoc signs by default; strip it so only the embed phase can sign.
        remove_signature!(File.join(source_framework, 'FreshCopy'))
        refute codesign_valid?(source_framework), 'fixture source must start unsigned'

        run_embed_frameworks_from!(source_dir, dest_dir, signing_env)

        dest_framework = File.join(dest_dir, 'FreshCopy.framework')
        assert File.file?(File.join(dest_framework, 'FreshCopy')),
               'dynamic framework must be copied into an empty Frameworks/ directory'
        assert codesign_valid?(dest_framework),
               'a freshly copied framework must be signed when signing is enabled'
      end
    end

    def test_does_not_sign_existing_destination_framework_when_signing_disabled
      [
        { 'CODE_SIGNING_REQUIRED' => 'NO' },
        { 'EXPANDED_CODE_SIGN_IDENTITY' => '' }
      ].each do |override|
        Dir.mktmpdir('rnfb-spm-embed-') do |root|
          source_dir = File.join(root, 'source')
          dest_dir = File.join(root, 'Frameworks')
          FileUtils.mkdir_p(source_dir)

          build_dynamic_framework(File.join(source_dir, 'AlreadyThere.framework'), 'AlreadyThere')
          dest_framework = File.join(dest_dir, 'AlreadyThere.framework')
          build_dynamic_framework(dest_framework, 'AlreadyThere')
          remove_signature!(File.join(dest_framework, 'AlreadyThere'))

          run_embed_frameworks_from!(source_dir, dest_dir, signing_env.merge(override))

          refute codesign_valid?(dest_framework),
                 "#{override.inspect} must leave an existing destination unsigned"
        end
      end
    end

    private

    def extract_embed_frameworks_from(script)
      match = script.match(/^embed_frameworks_from\(\) \{\n.*?\n\}$/m)
      refute_nil match,
                 'could not extract embed_frameworks_from() from rnfirebase_spm_embed_script'
      match[0]
    end

    def run_embed_frameworks_from!(source_dir, dest_dir, env = {})
      function_body = extract_embed_frameworks_from(rnfirebase_spm_embed_script)
      driver = <<~BASH
        set -euo pipefail
        app_frameworks_dir=#{shell_quote(dest_dir)}
        mkdir -p "${app_frameworks_dir}"

        #{function_body}

        embed_frameworks_from #{shell_quote(source_dir)}
      BASH

      stdout, stderr, status = Open3.capture3(env, '/bin/bash', '-c', driver)
      assert status.success?,
             "embed_frameworks_from failed (exit #{status.exitstatus})\n" \
             "stdout:\n#{stdout}\nstderr:\n#{stderr}"
      [stdout, stderr]
    end

    # Ad-hoc identity: signs without touching the keychain.
    def signing_env
      {
        'EXPANDED_CODE_SIGN_IDENTITY' => '-',
        'CODE_SIGNING_REQUIRED' => 'YES',
        'CODE_SIGNING_ALLOWED' => 'YES'
      }
    end

    def remove_signature!(binary)
      ok = system('/usr/bin/codesign', '--remove-signature', binary, out: File::NULL, err: File::NULL)
      assert ok, "codesign --remove-signature failed for #{binary}"
    end

    def codesign_valid?(framework_path)
      system('/usr/bin/codesign', '--verify', '--strict', framework_path, out: File::NULL, err: File::NULL)
    end

    def codesign_identifier(framework_path)
      _stdout, stderr, _status = Open3.capture3('/usr/bin/codesign', '-dv', framework_path)
      stderr[/^Identifier=(.+)$/, 1]
    end

    def shell_quote(path)
      "'#{path.to_s.gsub("'", "'\\''")}'"
    end

    def write_c_source(path)
      File.write(path, "int rnfb_spm_embed_fixture(void) { return 42; }\n")
    end

    def build_dynamic_framework(framework_path, binary_name)
      FileUtils.mkdir_p(framework_path)
      Dir.mktmpdir('rnfb-clang-') do |build|
        src = File.join(build, 'fixture.c')
        write_c_source(src)
        binary = File.join(framework_path, binary_name)
        ok = system('clang', '-dynamiclib', '-o', binary, src, out: File::NULL, err: File::NULL)
        assert ok, "clang -dynamiclib failed for #{binary_name}"
      end
    end

    def build_static_framework(framework_path, binary_name)
      FileUtils.mkdir_p(framework_path)
      Dir.mktmpdir('rnfb-ar-') do |build|
        src = File.join(build, 'fixture.c')
        obj = File.join(build, 'fixture.o')
        write_c_source(src)
        ok_c = system('clang', '-c', '-o', obj, src, out: File::NULL, err: File::NULL)
        assert ok_c, "clang -c failed for #{binary_name}"
        binary = File.join(framework_path, binary_name)
        ok_a = system('ar', 'rcs', binary, obj, out: File::NULL, err: File::NULL)
        assert ok_a, "ar rcs failed for #{binary_name}"
        file_out = `file -b "#{binary}"`
        assert_match(
          /ar archive|current ar archive/,
          file_out,
          "expected static fixture to be an ar archive, got: #{file_out}"
        )
      end
    end

    def build_fat_dynamic_framework(framework_path, binary_name)
      FileUtils.mkdir_p(framework_path)
      Dir.mktmpdir('rnfb-fat-') do |build|
        src = File.join(build, 'fixture.c')
        write_c_source(src)
        binary = File.join(framework_path, binary_name)
        ok = system(
          'clang', '-arch', 'x86_64', '-arch', 'arm64', '-dynamiclib',
          '-o', binary, src,
          out: File::NULL, err: File::NULL
        )
        assert ok, "clang fat -dynamiclib failed for #{binary_name}"
      end
    end
  end
end

# rubocop:enable Metrics, Style/Documentation
