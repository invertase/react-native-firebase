import { ConfigPlugin, WarningAggregator, withDangerousMod } from '@expo/config-plugins';
import type { ExpoConfig } from '@expo/config/build/Config.types';
import fs from 'fs';
import path from 'path';

import { PluginConfigType } from '../pluginConfig';
import { shouldApplyIosOpenUrlFix } from './openUrlFix';
import { resolveSceneDelegateFile } from './sceneLifecycle';

export const generatedTag = '@react-native-firebase/auth-openURL';

/**
 * Warm-path contract for the SceneDelegate reCAPTCHA patch.
 *
 * Firebase Auth presents reCAPTCHA in an in-app `SFSafariViewController` / auth session while the
 * app is already running, then returns via a custom-scheme URL. Upstream documents and samples
 * handle that return only in `scene(_:openURLContexts:)` (see Firebase phone-auth appendix and the
 * Auth quickstart `SceneDelegate`); they do not route Auth reCAPTCHA through
 * `scene(_:willConnectTo:options:)`. A cold start would also drop Auth's in-memory pending
 * verification, so this plugin intentionally patches the warm path only.
 */
export const sceneDelegateWarmPathContract = {
  handlesOpenURLContexts: true,
  handlesWillConnectTo: false,
  evidence: [
    'https://firebase.google.com/docs/auth/ios/phone-auth#appendix:-using-phone-sign-in-without-swizzling',
    'https://github.com/firebase/quickstart-ios/blob/main/authentication/AuthenticationExample/SceneDelegate.swift',
  ],
} as const;

// The block calls `Auth.auth().canHandle(_:)` through the Objective-C runtime (`FIRAuth`,
// `canHandleURL:`) instead of importing FirebaseAuth. Under SPM, when another pod also declares
// FirebaseAuth, Xcode builds it as a shared framework that the app target does not link, so a
// direct call fails to link.
export const sceneDelegateOpenUrlBlock: string = `\
// @generated begin ${generatedTag} - expo prebuild (DO NOT MODIFY)
  // Warm path only: Auth reCAPTCHA returns via openURLContexts while the app is running.
  // Cold-start scene connection is intentionally not patched (see sceneDelegateWarmPathContract).
  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    // Let Firebase Auth handle owned URLs (reCAPTCHA); forward the rest to Expo / RCTLinkingManager.
    let forwardedContexts = Set(URLContexts.filter { !Self.firebaseAuthCanHandle($0.url) })
    guard !forwardedContexts.isEmpty else {
      return
    }
    super.scene(scene, openURLContexts: forwardedContexts)
  }

  // Calls Firebase Auth's canHandleURL: through the Objective-C runtime, so the app target does
  // not link FirebaseAuth. FIRAuth, +auth and -canHandleURL: are FirebaseAuth's public Objective-C
  // names (@objc in Auth.swift).
  private static func firebaseAuthCanHandle(_ url: URL) -> Bool {
    let canHandleURL = NSSelectorFromString("canHandleURL:")
    guard let authClass = NSClassFromString("FIRAuth") as AnyObject?,
          let auth = authClass.perform(NSSelectorFromString("auth"))?.takeUnretainedValue() as? NSObject,
          auth.responds(to: canHandleURL)
    else {
      #if DEBUG
      print("[@react-native-firebase/auth] FIRAuth canHandleURL: not found; Firebase Auth reCAPTCHA redirect URLs are forwarded unhandled")
      #endif
      return false
    }
    typealias CanHandleURL = @convention(c) (AnyObject, Selector, NSURL) -> Bool
    let canHandle = unsafeBitCast(auth.method(for: canHandleURL), to: CanHandleURL.self)
    return canHandle(auth, canHandleURL, url as NSURL)
  }
// @generated end ${generatedTag}\
`;

// Matches the opening brace of a `SceneDelegate` class declaration so the override can be inserted
// as the first member.
const sceneDelegateClassMatcher = /class\s+SceneDelegate\s*:[^\n{]*\{\r?\n/;

const escapedGeneratedTag = generatedTag.replace(/[.*+?^${}()|[\]\\/]/g, '\\$&');
const generatedBlockPattern = `// @generated begin ${escapedGeneratedTag}\\b[\\s\\S]*?// @generated end ${escapedGeneratedTag}`;

// Earlier versions added this import next to `import Expo` for a direct `Auth.auth()` call.
const firebaseAuthImportLine = /^[ \t]*import[ \t]+FirebaseAuth[ \t]*\r?\n/m;
// Deliberately broad: a leftover import is harmless, a wrongly removed one breaks the build.
const possibleFirebaseAuthUse = /Auth|\bUser|ActionCode|MultiFactor|TOTP/;

// The block in the file's own line endings, so a CRLF file stays CRLF.
function blockFor(contents: string): string {
  return contents.includes('\r\n')
    ? sceneDelegateOpenUrlBlock.replace(/\n/g, '\r\n')
    : sceneDelegateOpenUrlBlock;
}

function upgradeEarlierBlock(contents: string, earlierBlock: string): string {
  const block = blockFor(contents);
  const upgraded = contents.replace(earlierBlock, () => block);
  const outsideBlockAndImport = upgraded.replace(block, '').replace(firebaseAuthImportLine, '');
  return possibleFirebaseAuthUse.test(outsideBlockAndImport)
    ? upgraded
    : upgraded.replace(firebaseAuthImportLine, '');
}

/**
 * Add an `openURLContexts` override that lets Firebase Auth handle reCAPTCHA redirects, then
 * forwards only unhandled contexts to `super` (Expo Router / RCTLinkingManager).
 *
 * A single block generated by an earlier version is replaced with the current one.
 *
 * Returns the modified contents, or null when the patch does not apply (already current, the
 * generated markers are not a single complete block, or the file is not a recognizable
 * `SceneDelegate` subclass).
 */
export function modifySceneDelegate(contents: string): string | null {
  const beginMarkers = contents.split(`// @generated begin ${generatedTag}`).length - 1;
  const blocks = contents.match(new RegExp(generatedBlockPattern, 'g')) ?? [];
  if (beginMarkers > 1 || blocks.length > 1) {
    return null;
  }
  if (blocks.length === 1) {
    const [block] = blocks as [string];
    if (block.replace(/\r\n/g, '\n') === sceneDelegateOpenUrlBlock) {
      return null;
    }
    return upgradeEarlierBlock(contents, block);
  }
  if (contents.includes(generatedTag)) {
    return null;
  }

  const match = contents.match(sceneDelegateClassMatcher);
  if (!match || match.index === undefined) {
    return null;
  }

  const insertionPoint = match.index + match[0].length;
  const newline = contents.includes('\r\n') ? '\r\n' : '\n';
  return `${contents.slice(0, insertionPoint)}${blockFor(contents)}${newline}${contents.slice(
    insertionPoint,
  )}`;
}

/**
 * Applies the reCAPTCHA `openURL` fix to `SceneDelegate.swift` on projects that use the UIScene
 * life cycle. On projects that still use the app-delegate life cycle this is a no-op, the
 * `withIosCaptchaOpenUrlFix` plugin handles those.
 */
export const withIosCaptchaSceneDelegateFix: ConfigPlugin<PluginConfigType> = (
  config: ExpoConfig,
  props?: PluginConfigType,
) => {
  if (!shouldApplyIosOpenUrlFix({ config, props })) {
    return config;
  }

  return withDangerousMod(config, [
    'ios',
    async config => {
      const resolution = resolveSceneDelegateFile(config.modRequest.platformProjectRoot);

      if (resolution.kind === 'missing') {
        return config;
      }

      if (resolution.kind === 'ambiguous') {
        WarningAggregator.addWarningIOS(
          '@react-native-firebase/auth',
          `Skipping iOS openURL fix because multiple SceneDelegate.swift files were found and none is uniquely co-located with AppDelegate (${resolution.candidates
            .map(candidate => path.relative(config.modRequest.platformProjectRoot, candidate))
            .join(', ')}). Firebase Auth reCAPTCHA redirect URLs may be forwarded to your router.`,
        );
        return config;
      }

      const sceneDelegatePath = resolution.path;
      const contents = await fs.promises.readFile(sceneDelegatePath, 'utf-8');
      const newContents = modifySceneDelegate(contents);

      if (newContents === null) {
        // Already patched is the common case and needs no warning; an unrecognized shape does.
        if (!contents.includes(generatedTag)) {
          WarningAggregator.addWarningIOS(
            '@react-native-firebase/auth',
            `Skipping iOS openURL fix because ${path.basename(
              sceneDelegatePath,
            )} is not a recognizable SceneDelegate subclass. Firebase Auth reCAPTCHA redirect URLs may be forwarded to your router.`,
          );
        }
        return config;
      }

      await fs.promises.writeFile(sceneDelegatePath, newContents);
      return config;
    },
  ]);
};
