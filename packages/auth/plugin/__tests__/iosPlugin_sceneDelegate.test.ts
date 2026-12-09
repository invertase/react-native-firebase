import fs from 'fs/promises';
import fsSync from 'fs';
import os from 'os';
import path from 'path';
import { afterEach, beforeEach, describe, expect, it, jest } from '@jest/globals';
import { WarningAggregator } from '@expo/config-plugins';
import type { AppDelegateProjectFile } from '@expo/config-plugins/build/ios/Paths';

import {
  modifySceneDelegate,
  generatedTag,
  sceneDelegateOpenUrlBlock,
  sceneDelegateWarmPathContract,
} from '../src/ios/sceneDelegate';
import {
  findSceneDelegateFile,
  infoPlistDeclaresSceneManifest,
  resolveSceneDelegateFile,
} from '../src/ios/sceneLifecycle';
import { withOpenUrlFixForAppDelegate } from '../src/ios/openUrlFix';

const SCENE_MANIFEST_PLIST = `<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0">
  <dict>
    <key>UIApplicationSceneManifest</key>
    <dict>
      <key>UIApplicationSupportsMultipleScenes</key>
      <false/>
    </dict>
  </dict>
</plist>
`;

describe('Config Plugin iOS Tests - sceneDelegate', () => {
  let tmpDir: string;

  beforeEach(async () => {
    jest.resetAllMocks();
    tmpDir = await fs.mkdtemp(path.join(os.tmpdir(), 'rnfb-scene-'));
  });

  afterEach(async () => {
    await fs.rm(tmpDir, { recursive: true, force: true });
  });

  describe('detection', () => {
    it('finds SceneDelegate.swift nested under the project directory', async () => {
      const projectDir = path.join(tmpDir, 'HelloWorld');
      await fs.mkdir(projectDir, { recursive: true });
      const scenePath = path.join(projectDir, 'SceneDelegate.swift');
      await fs.writeFile(scenePath, 'class SceneDelegate: ExpoAppSceneDelegate {\n}\n');

      expect(findSceneDelegateFile(tmpDir)).toBe(scenePath);
      expect(resolveSceneDelegateFile(tmpDir)).toEqual({ kind: 'found', path: scenePath });
    });

    it('finds SceneDelegate.swift at the ios root (bare-expo layout)', async () => {
      const scenePath = path.join(tmpDir, 'SceneDelegate.swift');
      await fs.writeFile(scenePath, 'class SceneDelegate: ExpoAppSceneDelegate {\n}\n');

      expect(findSceneDelegateFile(tmpDir)).toBe(scenePath);
    });

    it('ignores Pods and build directories', async () => {
      const podsDir = path.join(tmpDir, 'Pods', 'SomePod');
      await fs.mkdir(podsDir, { recursive: true });
      await fs.writeFile(path.join(podsDir, 'SceneDelegate.swift'), 'class SceneDelegate {}');

      expect(findSceneDelegateFile(tmpDir)).toBeNull();
      expect(resolveSceneDelegateFile(tmpDir)).toEqual({ kind: 'missing' });
    });

    it('prefers the SceneDelegate co-located with AppDelegate over a distractor target', async () => {
      // Multi-target fixture: extension SceneDelegate is found first by naive BFS if the
      // extension directory sorts before the app target; co-location with AppDelegate wins.
      const extensionDir = path.join(tmpDir, 'ShareExtension');
      const appDir = path.join(tmpDir, 'HelloWorld');
      await fs.mkdir(extensionDir, { recursive: true });
      await fs.mkdir(appDir, { recursive: true });
      const distractor = path.join(extensionDir, 'SceneDelegate.swift');
      const appScene = path.join(appDir, 'SceneDelegate.swift');
      await fs.writeFile(distractor, 'class SceneDelegate: UIResponder {}\n');
      await fs.writeFile(appScene, 'class SceneDelegate: ExpoAppSceneDelegate {\n}\n');
      await fs.writeFile(path.join(appDir, 'AppDelegate.swift'), 'class AppDelegate {}\n');

      expect(resolveSceneDelegateFile(tmpDir)).toEqual({ kind: 'found', path: appScene });
      expect(findSceneDelegateFile(tmpDir)).toBe(appScene);
      expect(findSceneDelegateFile(tmpDir)).not.toBe(distractor);
    });

    it('rejects ambiguity when multiple SceneDelegates are each co-located with an AppDelegate', async () => {
      for (const name of ['AppOne', 'AppTwo']) {
        const dir = path.join(tmpDir, name);
        await fs.mkdir(dir, { recursive: true });
        await fs.writeFile(path.join(dir, 'AppDelegate.swift'), `class AppDelegate_${name} {}\n`);
        await fs.writeFile(
          path.join(dir, 'SceneDelegate.swift'),
          `class SceneDelegate: ExpoAppSceneDelegate {}\n`,
        );
      }

      const resolution = resolveSceneDelegateFile(tmpDir);
      expect(resolution.kind).toBe('ambiguous');
      if (resolution.kind === 'ambiguous') {
        expect(resolution.candidates).toHaveLength(2);
      }
      expect(findSceneDelegateFile(tmpDir)).toBeNull();
    });

    it('detects the scene lifecycle from Info.plist when SceneDelegate.swift is absent', async () => {
      const projectDir = path.join(tmpDir, 'HelloWorld');
      await fs.mkdir(projectDir, { recursive: true });
      await fs.writeFile(path.join(projectDir, 'Info.plist'), SCENE_MANIFEST_PLIST);

      expect(findSceneDelegateFile(tmpDir)).toBeNull();
      expect(infoPlistDeclaresSceneManifest(tmpDir)).toBe(true);
    });

    it('reports false for an app-delegate lifecycle project', async () => {
      const projectDir = path.join(tmpDir, 'HelloWorld');
      await fs.mkdir(projectDir, { recursive: true });
      await fs.writeFile(path.join(projectDir, 'Info.plist'), '<plist><dict></dict></plist>');

      expect(infoPlistDeclaresSceneManifest(tmpDir)).toBe(false);
    });

    it('reports false for a missing or empty platform project root', () => {
      expect(infoPlistDeclaresSceneManifest(path.join(tmpDir, 'does-not-exist'))).toBe(false);
      expect(infoPlistDeclaresSceneManifest('')).toBe(false);
      expect(findSceneDelegateFile('')).toBeNull();
    });
  });

  describe('patching', () => {
    it('inserts a runtime canHandleURL: openURLContexts override into the SDK 58 SceneDelegate', async () => {
      const sceneDelegate = await fs.readFile(
        path.join(__dirname, './fixtures/SceneDelegate_sdk58.swift'),
        { encoding: 'utf8' },
      );

      const result = modifySceneDelegate(sceneDelegate);

      expect(result).not.toBeNull();
      expect(result).toContain('override func scene(_ scene: UIScene, openURLContexts');
      expect(result).toContain('Self.firebaseAuthCanHandle($0.url)');
      expect(result).toContain('NSClassFromString("FIRAuth")');
      expect(result).toContain('NSSelectorFromString("canHandleURL:")');
      expect(result).toContain('super.scene(scene, openURLContexts: forwardedContexts)');
      expect(result).not.toContain('firebaseauth');
      expect(result).toMatchSnapshot();
    });

    it('does not make the app target import or call FirebaseAuth directly', async () => {
      const sceneDelegate = await fs.readFile(
        path.join(__dirname, './fixtures/SceneDelegate_sdk58.swift'),
        { encoding: 'utf8' },
      );

      const result = modifySceneDelegate(sceneDelegate) as string;

      expect(result).not.toMatch(/^\s*import\s+FirebaseAuth\s*$/m);
      expect(result).not.toContain('Auth.auth()');
    });

    it('replaces a block generated by an earlier version with the current one', async () => {
      const sceneDelegate = await fs.readFile(
        path.join(__dirname, './fixtures/SceneDelegate_sdk58.swift'),
        { encoding: 'utf8' },
      );
      const earlierBlock = [
        `// @generated begin ${generatedTag} - expo prebuild (DO NOT MODIFY)`,
        '  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {',
        '    let forwardedContexts = Set(URLContexts.filter { !Auth.auth().canHandle($0.url) })',
        '    super.scene(scene, openURLContexts: forwardedContexts)',
        '  }',
        `// @generated end ${generatedTag}`,
      ].join('\n');
      const current = modifySceneDelegate(sceneDelegate) as string;
      const earlier = current
        .replace(sceneDelegateOpenUrlBlock, earlierBlock)
        .replace(/^(.*import Expo.*)$/m, '$1\nimport FirebaseAuth');
      expect(earlier).toMatch(/^import FirebaseAuth$/m);

      const upgraded = modifySceneDelegate(earlier);

      expect(upgraded).toBe(current);
      expect(modifySceneDelegate(upgraded as string)).toBeNull();
    });

    it('keeps import FirebaseAuth when other code in the file uses Firebase Auth', async () => {
      const sceneDelegate = await fs.readFile(
        path.join(__dirname, './fixtures/SceneDelegate_sdk58.swift'),
        { encoding: 'utf8' },
      );
      const earlierBlock = `// @generated begin ${generatedTag} - expo prebuild (DO NOT MODIFY)\n// @generated end ${generatedTag}`;
      const current = modifySceneDelegate(sceneDelegate) as string;
      const earlier = `import FirebaseAuth\n${current.replace(
        sceneDelegateOpenUrlBlock,
        earlierBlock,
      )}\nfunc signOut() { try? Auth.auth().signOut() }\n`;

      const upgraded = modifySceneDelegate(earlier) as string;

      expect(upgraded).toContain(sceneDelegateOpenUrlBlock);
      expect(upgraded).toMatch(/^import FirebaseAuth$/m);

      const typeOnly = earlier.replace(
        'func signOut() { try? Auth.auth().signOut() }',
        'var currentUser: User?',
      );
      expect(modifySceneDelegate(typeOnly) as string).toMatch(/^import FirebaseAuth$/m);
    });

    it('treats a current block with CRLF line endings as already patched', async () => {
      const sceneDelegate = await fs.readFile(
        path.join(__dirname, './fixtures/SceneDelegate_sdk58.swift'),
        { encoding: 'utf8' },
      );
      const current = modifySceneDelegate(sceneDelegate) as string;

      expect(modifySceneDelegate(current.replace(/\n/g, '\r\n'))).toBeNull();
    });

    it('keeps a CRLF file CRLF when inserting or upgrading the block', async () => {
      const sceneDelegate = await fs.readFile(
        path.join(__dirname, './fixtures/SceneDelegate_sdk58.swift'),
        { encoding: 'utf8' },
      );
      const crlf = (text: string) => text.replace(/\r?\n/g, '\r\n');
      const current = modifySceneDelegate(sceneDelegate) as string;
      const earlierBlock = `// @generated begin ${generatedTag} - expo prebuild (DO NOT MODIFY)\n// @generated end ${generatedTag}`;

      const inserted = modifySceneDelegate(crlf(sceneDelegate)) as string;
      const upgraded = modifySceneDelegate(
        crlf(current.replace(sceneDelegateOpenUrlBlock, earlierBlock)),
      ) as string;

      expect(inserted).toBe(crlf(current));
      expect(upgraded).toBe(crlf(current));
      expect(inserted).not.toMatch(/[^\r]\n/);
    });

    it('logs in Debug builds when the FIRAuth lookup fails', () => {
      expect(sceneDelegateOpenUrlBlock).toMatch(
        /else \{\n\s*#if DEBUG\n\s*print\("\[@react-native-firebase\/auth\][^"]*"\)\n\s*#endif\n\s*return false/,
      );
    });

    it('leaves the file alone when the generated markers are not a single complete block', async () => {
      const sceneDelegate = await fs.readFile(
        path.join(__dirname, './fixtures/SceneDelegate_sdk58.swift'),
        { encoding: 'utf8' },
      );
      const current = modifySceneDelegate(sceneDelegate) as string;
      const missingEnd = current.replace(`// @generated end ${generatedTag}`, '');
      const twoBlocks = current.replace(
        sceneDelegateOpenUrlBlock,
        `${sceneDelegateOpenUrlBlock}\n${sceneDelegateOpenUrlBlock}`,
      );

      const strayBegin = current.replace(
        'class SceneDelegate',
        `// @generated begin ${generatedTag} - stray\nclass SceneDelegate`,
      );

      expect(modifySceneDelegate(missingEnd)).toBeNull();
      expect(modifySceneDelegate(twoBlocks)).toBeNull();
      expect(modifySceneDelegate(strayBegin)).toBeNull();
    });

    it('encodes the warm-path-only reCAPTCHA contract (no willConnectTo handler)', async () => {
      // Evidence: Firebase phone-auth appendix + Auth quickstart SceneDelegate only document
      // openURLContexts for reCAPTCHA; pending Auth verification is in-memory on a live app.
      expect(sceneDelegateWarmPathContract.handlesOpenURLContexts).toBe(true);
      expect(sceneDelegateWarmPathContract.handlesWillConnectTo).toBe(false);
      expect(sceneDelegateWarmPathContract.evidence.length).toBeGreaterThan(0);

      const sceneDelegate = await fs.readFile(
        path.join(__dirname, './fixtures/SceneDelegate_sdk58.swift'),
        { encoding: 'utf8' },
      );
      const result = modifySceneDelegate(sceneDelegate) as string;

      expect(result).toContain('openURLContexts');
      expect(result).toContain('Warm path only');
      // No cold-start scene-connection override is generated.
      expect(result).not.toMatch(/override func scene\([^)]*willConnectTo/);
    });

    it('returns null when already patched, so prebuild is idempotent', async () => {
      const sceneDelegate = await fs.readFile(
        path.join(__dirname, './fixtures/SceneDelegate_sdk58.swift'),
        { encoding: 'utf8' },
      );

      const once = modifySceneDelegate(sceneDelegate) as string;
      expect(modifySceneDelegate(once)).toBeNull();
      expect(once.match(new RegExp(generatedTag, 'g'))).toHaveLength(2);
    });

    it('returns null for a file that is not a SceneDelegate subclass', () => {
      expect(modifySceneDelegate('import Expo\n\nstruct Unrelated {}\n')).toBeNull();
    });
  });

  describe('app delegate fix defers to the scene lifecycle', () => {
    async function makeSceneProject(): Promise<string> {
      const projectDir = path.join(tmpDir, 'HelloWorld');
      await fs.mkdir(projectDir, { recursive: true });
      await fs.writeFile(
        path.join(projectDir, 'SceneDelegate.swift'),
        'class SceneDelegate: ExpoAppSceneDelegate {\n}\n',
      );
      return projectDir;
    }

    function makeConfig(appDelegate: string, platformProjectRoot: string) {
      return {
        name: 'TestName',
        slug: 'TestSlug',
        plugins: ['expo-router'],
        modRequest: { projectRoot: tmpDir, platformProjectRoot } as any,
        modResults: {
          path: path.join(platformProjectRoot, 'AppDelegate.swift'),
          language: 'swift',
          contents: appDelegate,
        } as AppDelegateProjectFile,
        modRawConfig: { name: 'TestName', slug: 'TestSlug' },
      };
    }

    it('does not warn when the AppDelegate has no openURL but the project uses scenes', async () => {
      await makeSceneProject();
      const appDelegate = await fs.readFile(
        path.join(__dirname, './fixtures/AppDelegate_sdk58.swift'),
        { encoding: 'utf8' },
      );
      const spy = jest
        .spyOn(WarningAggregator, 'addWarningIOS')
        .mockImplementation(() => undefined);

      const result = withOpenUrlFixForAppDelegate({
        config: makeConfig(appDelegate, tmpDir),
        props: undefined,
      });

      expect(result.modResults.contents).toBe(appDelegate);
      expect(spy).not.toHaveBeenCalled();
    });

    it('does not throw or warn when captchaOpenUrlFix is forced on and SceneDelegate.swift exists', async () => {
      await makeSceneProject();
      const appDelegate = await fs.readFile(
        path.join(__dirname, './fixtures/AppDelegate_sdk58.swift'),
        { encoding: 'utf8' },
      );
      const spy = jest
        .spyOn(WarningAggregator, 'addWarningIOS')
        .mockImplementation(() => undefined);

      const result = withOpenUrlFixForAppDelegate({
        config: makeConfig(appDelegate, tmpDir),
        props: { ios: { captchaOpenUrlFix: true } },
      });

      expect(result.modResults.contents).toBe(appDelegate);
      expect(spy).not.toHaveBeenCalled();
    });

    it('warns instead of throwing when Info.plist declares scenes but SceneDelegate.swift is missing', async () => {
      const projectDir = path.join(tmpDir, 'HelloWorld');
      await fs.mkdir(projectDir, { recursive: true });
      await fs.writeFile(path.join(projectDir, 'Info.plist'), SCENE_MANIFEST_PLIST);
      const appDelegate = await fs.readFile(
        path.join(__dirname, './fixtures/AppDelegate_sdk58.swift'),
        { encoding: 'utf8' },
      );
      const spy = jest
        .spyOn(WarningAggregator, 'addWarningIOS')
        .mockImplementation(() => undefined);

      const result = withOpenUrlFixForAppDelegate({
        config: makeConfig(appDelegate, tmpDir),
        props: { ios: { captchaOpenUrlFix: true } },
      });

      expect(result.modResults.contents).toBe(appDelegate);
      expect(spy).toHaveBeenCalledTimes(1);
      expect(spy).toHaveBeenCalledWith(
        '@react-native-firebase/auth',
        expect.stringContaining('no SceneDelegate.swift was found'),
      );
    });

    it('still throws for an app-delegate lifecycle project with no openURL method', async () => {
      const appDelegate = await fs.readFile(
        path.join(__dirname, './fixtures/AppDelegate_noOpenURL_sdk53.swift'),
        { encoding: 'utf8' },
      );
      // No SceneDelegate.swift and no scene manifest were written to tmpDir.
      expect(fsSync.existsSync(path.join(tmpDir, 'HelloWorld'))).toBe(false);

      expect(() =>
        withOpenUrlFixForAppDelegate({
          config: makeConfig(appDelegate, tmpDir),
          props: { ios: { captchaOpenUrlFix: true } },
        }),
      ).toThrow("Failed to apply iOS openURL fix because no 'openURL' method was found");
    });
  });
});
