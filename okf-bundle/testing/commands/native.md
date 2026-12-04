---
type: Reference
title: 'Agent commands: native lint, unit tests, codegen'
description: 'Allowlisted Android Java/Kotlin format, iOS Ruby lint and tests, Android JVM and iOS XCTest unit tests, TurboModule codegen, and their traps.'
tags: [testing, agents, commands, android, ios]
timestamp: 2026-12-02T00:00:00Z
---

# Agent commands: native lint, unit tests, codegen

Part of [Agent command policy](../agent-command-policy.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Canonical registry

Rows of the canonical registry that this file owns. Other rows: [registry index](../agent-command-policy.md#canonical-registry).

| Intent | Command | Never use instead |
| --- | --- | --- |
| Android Java format / lint | `yarn lint:android` (Java only; not Kotlin) | `yarn google-java-format`, bare `google-java-format`, `google-java-format -i`, `npx google-java-format`, using this script on `.kt` |
| Android Kotlin format | repo-root `./gradlew ktlintFormat` with `-PinternalKtlintGitFilter=` (newline-separated repo-root-relative `packages/*/android/**/*.kt` and, if touched, `tests/android/**/*.kt`) | `ktlint` / `npx ktlint`; yarn format scripts; `cd tests/android && ./gradlew …`; other Gradle ktlint tasks; `-PrnfbKtlintGitFilter` on the **root** wrapper |
| iOS Ruby lint (RuboCop) | `yarn lint:ruby` (also runs inside `yarn tests:ios:ruby`) | ad-hoc `rubocop`, `bundle exec rubocop` without the Gemfile/config |
| Android JVM unit tests | `yarn tests:android:unit` | ad-hoc `./gradlew …` outside this yarn script; bare Robolectric/JUnit IDE-only as the agent gate |
| iOS XCTest unit tests (in-package) | `yarn tests:ios:unit` | ad-hoc `xcodebuild test`; CocoaPods `test_spec`; `tests/ios/testingTests` host UI tests |
| iOS Ruby unit tests (SPM / CocoaPods helpers) | `yarn lint:ruby` / `yarn tests:ios:ruby` (after root `yarn` or `yarn ruby:install` when gems are missing) | ad-hoc `ruby packages/app/__tests__/…_test.rb`, bare `ruby …/run_with_coverage.rb` without the yarn script as the agent gate |
| TurboModule codegen (all migrated / CI) | `yarn codegen:verify` (wipe + regen + diff); `yarn codegen:all` for local regen via package scripts | ad-hoc CLI without wipe; inventing alternate codegen yarn scripts — see [TurboModule codegen](#turbomodule-codegen) |

<a id="android-java-format"></a>

### Android Java format

- There is **no** `yarn google-java-format` script. Invented `google-java-format` / `npx google-java-format` invocations are forbidden.
- **Canonical:** `yarn lint:android` (repo root) — wraps `google-java-format --set-exit-if-changed --replace` on **Java** under `packages/*/android/src` and fails if the tree would change. Outside a git work tree (for example an rsync copy of the checkout) it skips the `git diff` step and relies on the formatter exit alone. It does **not** format Kotlin.
- **Needs JDK 21+:** the bundled `google-java-format` 1.35.0 jar runs on whatever `java` is first on `PATH` (not Gradle's JDK). On JDK < 21 it fails many files, untouched ones included, with `NoClassDefFoundError: com/sun/tools/javac/tree/JCTree$JCAnyPattern`. This is a host JDK problem, not a formatting failure. Put a JDK 21 first on `PATH` for the same command, e.g. `J21="$(/usr/libexec/java_home -v 21 -F)" && PATH="$J21/bin:$PATH" yarn lint:android` (macOS; stops if no JDK 21 is found. Without `-F`, `java_home` returns another installed JDK instead of failing; a Homebrew `/opt/homebrew/opt/openjdk@21/bin` works as the `PATH` entry instead).

<a id="android-kotlin-format"></a>

### Android Kotlin format

- **Canonical:** repo-root `./gradlew ktlintFormat` (the root wrapper forwards into `tests/android`). Do **not** invent a yarn wrapper, a `ktlint` CLI, or `cd tests/android && ./gradlew …`.
- Pass `-PinternalKtlintGitFilter=` with newline-separated **repo-root-relative** paths (`packages/<pkg>/android/**/*.kt`; `tests/android/**/*.kt` when those files are in the diff). The root wrapper remaps that property; do not pass `-PrnfbKtlintGitFilter` to **root** `./gradlew`. Omit or empty filter → **no** `.kt` files formatted.
- Other Gradle tasks stay yarn-only (`tests:android:unit` / `:build` / Jacoco rows). `ktlintFormat` is the Gradle exception, not a license to invent Gradle.

### Android build / unit / Jacoco

- **Do not** invent `cd tests && yarn install`, then bare `./gradlew` from an arbitrary cwd.
- Unit: **`yarn tests:android:unit`** only. Runner choice and `@Config` / `sdk` policy: [AndroidTest-AD-1](../android-architecture-decisions.md#androidtest-ad-1).
- Merged coverage after e2e: **`yarn tests:android:post-e2e-coverage`** (Codecov path is `jacocoTestReport`, not e2e-only `jacocoAndroidTestReport`) — [coverage design](../coverage-design.md).
- Optional explicit merge: **`yarn tests:android:test:jacoco-report`**.

### iOS XCTest (in-package)

- **Canonical:** `yarn tests:ios:unit` — discovers `packages/*/ios/*UnitTests/*.xcodeproj`, macOS destination, writes `coverage/ios-unit/lcov.info` and **merges into** `coverage/ios-native/lcov.info` ([IosTest-AD-1](../ios-architecture-decisions.md#iostest-ad-1); [coverage design](../coverage-design.md)).
- **Forbidden as the agent gate:** ad-hoc `xcodebuild test`, CocoaPods `test_spec`, `tests/ios/testingTests` host UI tests.

### iOS Ruby (SPM helpers)

<a id="ios-ruby-spm-helpers"></a>

- **Canonical:** `yarn tests:ios:ruby` — discovers all `packages/app/__tests__/*_test.rb`, SimpleCov → `coverage/ios-ruby/lcov.info`, Codecov flag `ios-ruby`.
- **CI home:** `tests_e2e_ios.yml` (debug + spm) only — not Jest / `tests_e2e_other.yml`.
- **Forbidden as the agent gate:** `ruby packages/app/__tests__/firebase_spm_test.rb` (or any single-suite / bare-ruby invocation). One-off debugging may use bare ruby locally; gate close / handoff evidence must cite the yarn target.
- First-time / Gemfile change: **`yarn ruby:install`** (or root `yarn`, which runs it via `postinstallDev`). Path via committed `.bundle/config`. When `bundle` is not on PATH, the `ruby` on PATH is older than 3.3.1, or `bundle --version` fails (macOS system Ruby 2.6 cannot load the lockfile's Bundler), `yarn ruby:install` **skips with exit 0** and prints one `ruby:install:` line naming why (no setup-ruby required in lint/Jest/Android CI). Host setup: [CONTRIBUTING § Ruby for iOS and macOS work](../../../CONTRIBUTING.md#ruby-for-ios-and-macos-work). CI uses `BUNDLE_FROZEN=true bundle install` **before** yarn in e2e/publish workflows; after yarn, `yarn ruby:install` is a no-op (`bundle check` succeeds). Do not `gem update cocoapods xcodeproj`.
- **Host Ruby floor:** `>= 3.3.1`. Ruby **3.3.0** cannot load lockfile `simplecov` **1.1.1** (`anonymous block parameter is also used within block`, CRuby [#20090](https://bugs.ruby-lang.org/issues/20090)). Do **not** downgrade simplecov to paper over it. With rbenv, pin a newer patch (e.g. `RBENV_VERSION=3.3.3`).
- Never `bundle install --gemfile=packages/app/__tests__/Gemfile`. That writes a gitignored vendor tree under `packages/app/__tests__/vendor/` and then `yarn lint:js` explodes. See [JS lint / Bundler vendor](core.md#js-lint-bundler-vendor).
- Blocking when Ruby sources or `*_test.rb` touched: [validation checklist § iOS Ruby](../validation/native-unit.md#ios-ruby-unit-tests).

### TurboModule codegen

<a id="turbomodule-codegen"></a>

- **`cd packages/<pkg> && yarn ios:codegen`** (or `yarn android:codegen`) often fails with **`unknown command 'codegen'`** after a clean `yarn` — `@react-native-community/cli` resolves from the **test app** workspace.
- Package scripts **wipe then regen** the configured `--outputPath` ([NewArch-AD-22](../../new-architecture/decisions/codegen-and-toolchain.md#newarch-ad-22--codegen-is-wipe-then-regen-on-the-configured-outputpath--accepted)). Prefer those yarn scripts when CLI resolution works.
- **Canonical (mobile toolchain from `tests/`):** use each package's `yarn android:codegen` / `yarn ios:codegen` script, which delegates to [`scripts/codegen-package.mjs`](../../../scripts/codegen-package.mjs). The shared runner wipes the configured output path and invokes the pinned mobile CLI from `tests/`; do not run the CLI manually. RN 0.86 emits `ResultT` natively, so the former inject script is retired ([NewArch-AD-21](../../new-architecture/decisions/codegen-and-toolchain.md#newarch-ad-21--interim-ios-resultt-alias-without-full-codegen-regen--superseded-exit-complete)).
- **CI / library packages:** `yarn codegen:verify`. Library vs test-app codegen (committed trees, `includesGeneratedCode`, git-diff guard, test-app dump gitignore): [NewArch-AD-5](../../new-architecture/decisions/codegen-and-toolchain.md#newarch-ad-5--commit-generated-code--accepted). Test-app iOS CLI `--outputPath` is `ios` (project base); wipe is `ios/build/generated/ios` plus `tests/ios/Package.swift` and sibling app dumps.
- After **library** regen: commit the generated trees named in NewArch-AD-5, then `:build` + Metro reset-cache before `:test-cover`.
