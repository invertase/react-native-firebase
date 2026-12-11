# Introduction

First, thank you for considering contributing to React Native Firebase! It's people like you that make the open source community such a great community! 😊

We welcome any type of contribution, not just code. You can help with;

- **QA**: file bug reports, the more details you can give the better (e.g. platform versions, screenshots SDK versions & logs)
- **Docs**: improve reference coverage, add more examples, fix typos or anything else you can spot.
  - At the top of every page on our docs site you can click the `Edit Page` button to go to that pages markdown file or TypeScript definition file, or view the [documents](https://github.com/invertase/react-native-firebase/tree/main/docs) directly
- **Community**: presenting the project at meetups, organizing a dedicated meetup for the local community, ...
- **Code**: take a look at the [open issues](issues). Even if you can't write code, commenting on them, showing that you care about a given issue matters.

---

## Project Guidelines

### How can we help you get comfortable contributing?

It is normal for a first pull request to be a potential fix for a problem but moving on from there to helping the project's direction can be difficult.

We try to help contributors cross that barrier by offering good first step issues (labeled `good-first-issue`). These issues can be fixed without feeling like you are stepping on toes. Ideally, these are non-critical issues that are well defined. They will be purposely avoided by mature contributors to the project, to make space for others.

Additionally issues labeled with the `Help:` prefix can also be picked up, these may not necessarily require code changes but rather help with debugging and finding the cause of the issue whether it's a bug or a users incorrect setup of the library or project.

We aim to keep all project discussion inside GitHub issues. This is to make sure valuable discussion is accessible via search. If you have questions about how to use the library, or how the project is running - GitHub issues are the go-to tool for this project.

### What if you only know how to develop for one platform?

This is normal don't worry - not everyone can develop native code for Obj-C and Java, we understand that.

Although we won't merge Pull Requests unless they support all applicable platforms, we do however recommend that you still submit a PR
for the Platform that you do know and then label it as either `Help: iOS` or `Help: Android` (or post a comment requesting it to be labeled).
This will allow other contributors to help add the missing platform support by making changes to your existing PR.

### Our expectations on you as a contributor

To quote [@alloy](https://github.com/alloy) from [this issue](https://github.com/Moya/Moya/issues/135):

> Do not ever feel bad for not contributing to open source.

We want contributors to provide ideas, keep the ship shipping and to take some of the load from others. It is non-obligatory; we’re here to get things done in an enjoyable way. :trophy:

We do ask though that you follow the conduct guidelines set out in our [Code of Conduct](/CODE_OF_CONDUCT.md) throughout your contribution journey.

### What about if you have problems that cannot be discussed in a public issue?

You can reach out to us directly via Discord direct messages or Twitter if you'd like to discuss something privately, alternatively you can also email us at `oss[at]invertase.io`

#### Project Owners

- [Ehesp](https://github.com/Ehesp)
  - Twitter: [@elliothesp](https://x.com/elliothesp)
  - Discord: `Alias#3980`

---

## Code Guidelines

### Your First Contribution

Working on your first Pull Request? You can learn how from this _free_ series, [How to Contribute to an Open Source Project on GitHub](https://app.egghead.io/playlists/how-to-contribute-to-an-open-source-project-on-github).

### Implementation Guidelines

- Ensure any new JS implementations mirror the official Firebase JS SDK implementation.
  - This includes matching up with the same method names, types, usages, inputs and outputs.
  - In some instances this is not always possible.
- Methods/Features that are specific to a single platform only should be documented as such and the types description `@platform` annotated;

  ```ts
  export SomeInterface {
    /**
     * A cool method.
     *
     * @platform ios iOS
     */
    aCoolMethod(): Promise<null>;
  }
  ```

  - If a method works on both platforms then there's no need to annotate it

- Name your native code methods the same as the JS method name
  - e.g. the Android (`@ReactMethod`) implementation of `signInWithEmailAndPassword()` is named `signInWithEmailAndPassword`

### Updating React Native (or the Codegen toolchain)

The New Architecture commits generated native code (CMake files, podspecs, JSI/spec C++/Java) under `packages/*/**/generated/`. These artifacts are **RN-version-specific templates**, so a React Native bump is a **coordinated breaking change**, not a routine dependency update. Do it in one change:

1. **Bump the mobile app RN (and macOS only when that stack moves).** Update `tests/package.json` (`react-native`, CLI / `@react-native/*`) for mobile + codegen. Update `tests-macos/package.json` (`react-native`, `react-native-macos`) only when the macOS pair advances. Do **not** reintroduce blanket root `resolutions` for `react-native` / `@react-native/codegen` / CLI — each app pins its own line; codegen resolves from **`tests/`**. Never float the toolchain (`latest`, `*`, `^x.y`). Individual packages must not declare their own `react-native` devDependency. See [test app dependency pins](okf-bundle/testing/test-app-dependency-pins.md).
2. `yarn install` and verify pins: from `tests/` and `tests-macos/` report their expected `react-native` versions; `rg 'react-native@npm:' yarn.lock` should show the intended line(s) (plus `react-native-macos` for the macOS app).
3. **Regenerate all native artifacts** when the **mobile** RN/codegen line changes: `yarn codegen:all` (wipe-then-regen on each configured `--outputPath` via [`scripts/codegen-package.mjs`](scripts/codegen-package.mjs) — [NewArch-AD-22](okf-bundle/new-architecture/decisions/codegen-and-toolchain.md#newarch-ad-22--codegen-is-wipe-then-regen-on-the-configured-outputpath--accepted)), then review the diff — macro/podspec/JSI churn is expected on an RN bump.
4. **Rebuild native on both platforms** (iOS + Android) and run the e2e suite; generated changes only take effect after a native rebuild. Rebuild/run macOS Jet from `tests-macos/` when that app's native shell or Metro entry changed.
5. `yarn codegen:verify` must pass (it re-runs wipe+regen via `codegen-package.mjs` and fails on any drift). If it flags drift on an unchanged RN, the mobile toolchain is mis-pinned — fix the `tests/` pins, do not commit the drift.

See [NewArch-AD-20](okf-bundle/new-architecture/decisions/codegen-and-toolchain.md#newarch-ad-20--pin-the-rncodegen-toolchain-rn-bumps-are-coordinated-breaking-changes--accepted) for the rationale.

---

## Local Setup

To get started locally the following steps are required:

### Step 1: Clone the repository

```bash
git clone https://github.com/invertase/react-native-firebase.git
cd react-native-firebase
```

### Step 2: Install test project dependencies

Use a Node version within the `engines` range of the package build tool, `react-native-builder-bob`, at the version the packages depend on (`npm view react-native-builder-bob@<version> engines`). Yarn does not check it, so an older Node installs without a warning. The test apps also declare their own `engines.node`.

```bash
yarn
bash .github/workflows/scripts/install-homebrew-rnfb.sh applesimutils xcbeautify
```

> Note that this project is a mono-repo, so you only need to install NPM dependencies once at the root of the project with `yarn`.

Root `yarn` also installs the root Gemfile gems through `yarn ruby:install`. Read the Ruby requirement below before you run it on a Mac.

<a id="ruby-for-ios-and-macos-work"></a>

### Ruby for iOS and macOS work

The root Gemfile gems (CocoaPods, RuboCop, SimpleCov) need **Ruby 3.3.1 or newer** with Bundler. Ruby 3.3.0 cannot load the locked SimpleCov. The Ruby that ships with macOS (`/usr/bin/ruby`, 2.6) is too old, and its `/usr/bin/bundle` cannot load the lockfile's Bundler. Put a current Ruby first on `PATH`, for example Homebrew's (`brew install ruby`, then add `$(brew --prefix ruby)/bin` to `PATH`) or one managed by rbenv or asdf. Then run `yarn ruby:install`.

When `bundle` is missing, the `ruby` on `PATH` is too old, or `bundle` cannot run, root `yarn` still succeeds: `yarn ruby:install` prints one `ruby:install:` line saying why and skips the gems. JavaScript, Jest, Android and `yarn lint` work without them. iOS and macOS CocoaPods installs (`yarn tests:ios:pod:install`, `yarn tests:macos:pod:install`) and `yarn tests:ios:ruby` need them.

## Testing Code

### Jest Testing

The project supports JS only testing through Jest. The following package scripts are exported to help you run tests;

- `yarn tests:jest` - run Jest tests once and exit.
- `yarn tests:jest-watch` - run Jest tests in interactive mode and watch for changes.
- `yarn tests:jest-coverage` - run Jest tests with coverage. Coverage is output to `./coverage`.

### End-to-end Testing

The project has a Detox powered end-to-end testing app located in `/tests`.

To run end-to-end tests for `Android`, please run:

- `yarn tests:android:build` - builds `Android` test application.
- `yarn tests:packager:jet-reset-cache` - runs JavaScript bundler.
- `yarn tests:emulator:start` - runs Firestore emulator for Firestore tests.
  - Note: for Windows you will need `yarn tests:emulator:start:windows`
- `yarn tests:android:test` - runs tests using Detox library. Tests for each package can be found in the `e2e` directory (i.e. `[PACKAGE]/e2e/*.e2e.js`)

To run end-to-end tests for `iOS`, please run:

- `yarn tests:ios:pod:install`
- `yarn tests:ios:build` - builds `iOS` test application.
- `yarn tests:packager:jet-reset-cache` - runs JavaScript bundler.
- `yarn tests:emulator:start` - runs Firestore emulator for Firestore tests.
- `yarn tests:ios:test` - runs tests using Detox library. Tests for each package can be found in the `e2e` directory (i.e. `[PACKAGE]/e2e/*.e2e.js`)

To run end-to-end tests for `Other`, please run:

- `yarn tests:macos:pod:install`
- `yarn tests:macos:build` - builds `macOS` test application.
- `yarn tests:macos:packager:jet` / `yarn tests:macos:packager:jet-reset-cache` - runs JavaScript bundler (from `tests-macos/`). Do not use the mobile packager (`yarn tests:packager:*`) for macOS Jet.
- `yarn tests:emulator:start` - runs Firestore emulator for Firestore tests.
- `yarn tests:macos:test-cover` - runs tests (Jet; no Detox). Tests for each package can be found in the `e2e` directory (i.e. `[PACKAGE]/e2e/*.e2e.js`)

See [the local testing guide](https://github.com/invertase/react-native-firebase/blob/main/tests/README.md) to get started
with `e2e` testing this project.

**iOS toolchain (contributors and CI):** use **Xcode 27** (stable), the **iOS 27.0** simulator runtime, and **Device Hub** for simulator UI — not legacy **Simulator.app** launch patterns. E2e mobile fixtures track **React Native 0.88.0-rc.3** and **Expo SDK 58** in `test-expo/` ([pins](okf-bundle/testing/test-app-dependency-pins.md#current-pins)). Canonical commands and host setup: [running e2e § Apple host toolchain](okf-bundle/testing/running-e2e.md#apple-host-toolchain-local). CI behaviour: [iOS CI workflows](okf-bundle/ci-workflows/ios.md#apple-ci-toolchain-xcode-27). Optional Tart VM stress runs are [suspended](okf-bundle/testing/local-ios-e2e-reproduction.md#status-suspended); an **iOS 26.5** runtime does not satisfy the iOS 27 / UIScene gates.

---

## Submitting code for review

All code changes should be submitted as a pull request to the main branch.

User docs, durable OKF, `AGENTS.md`, and `CONTRIBUTING.md` belong on the **same change set before** `independent-review` — [change authoring workflow](okf-bundle/testing/change-authoring-workflow.md#primary-loop). Do not add those files after a frozen review without another `independent-review`.

The bigger the pull request, the longer it will take to review and merge. Try to break down large pull requests in smaller chunks that are easier to review and merge. It is also always helpful to have some context for your pull request. What was the purpose? Why does it matter to you? Tag in any linked issues.

To aid review we also ask that you fill out the PR template as much as possible.

> Please use draft pull requests if the pull request is not yet complete.

### Your PR title

Commit subjects and Pull Request titles use [Conventional Commits](https://www.conventionalcommits.org/). Full rules, including the squash/amend exception to **fix** a non-conforming subject: [OKF documentation policy § pull requests](okf-bundle/documentation-policy.md#pull-requests).

#### Examples

- `docs(analytics): added extra example for logEvent`
- `tests(perf): should throw invalid arg error`
- `fix(firestore,android): fixed NPE crash`
- `feat(functions): add support for function timeouts`

See the [Conventional Commits](https://www.conventionalcommits.org/) specification for more information.

### Code review process

Pull Requests to main require two or more peer-review approvals and passing status checks before they can be merged.

Reviews of Pull Requests are based on the following acceptance critical:

- Does the PR provide cross-platform support?
  - i.e. if adding a new feature then does the implementation provide iOS and Android support.
  - Pull Requests should not be merged unless both platforms are supported (unless the feature is specific to one platform only)
- Pull Request follows the Firebase Web SDKs API/implementation.
  - In some instances this is not always possible.
- If APIs have changed;
  - Has the documentation been updated?
  - Have the TypeScript types been added?
- Have the tests been updated or new tests been added to test newly implemented or changed functionality.
  - E2E tests.
  - Other tests through Jest.
- Do all CI checks pass.

Merging a PR into `main` does **not** automatically create or publish new npm versions. Package publish is a maintainer workflow — [maintainer publish](okf-bundle/monorepo-tooling/maintainer-publish.md).

## [No Brown M&M's](http://en.wikipedia.org/wiki/Van_Halen#Contract_riders)

If you made it all the way to the end, bravo dear user, we love you. You can include the 🔥 emoji at the bottom of your issue or PR to signal to us that you did in fact read this file and are trying to conform to it as best as possible: `:fire:`.
