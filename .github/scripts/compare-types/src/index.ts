/**
 * Entry point for the type comparison script.
 *
 * Usage (from repo root):
 *   yarn compare:types
 *
 * Requires the RN Firebase packages to be built first:
 *   yarn build:all:build
 *
 * Exit codes:
 *   0 — all differences are documented in the package config files
 *   1 — undocumented differences, stale registry entries in config (resolved
 *       APIs still listed as missing/extra/different), or a required file missing
 */

import fs from 'fs';
import path from 'path';
import { packages, REPO_ROOT } from './registry';
import { parseModularFiles } from './parse';
import { compare } from './compare';
import { printReport } from './report';
import type { ComparisonResult } from './types';

function checkFilesExist(paths: string[], context: string): void {
  for (const p of paths) {
    if (!fs.existsSync(p)) {
      console.error(`\n❌ Required file not found: ${p}`);
      console.error(`   Context: ${context}`);
      process.exit(1);
    }
  }
}

// The comparison reads root node_modules/firebase, so every firebase pin must
// match the version packages/app ships to consumers.
const FIREBASE_PIN_FILES = [
  'package.json',
  'packages/app/package.json',
  'tests/package.json',
  'tests-macos/package.json',
];

function checkFirebasePinsInSync(): void {
  const pins = FIREBASE_PIN_FILES.map(file => {
    const pkg = JSON.parse(fs.readFileSync(path.join(REPO_ROOT, file), 'utf8'));
    return [file, pkg.dependencies?.firebase ?? pkg.devDependencies?.firebase] as const;
  });
  if (new Set(pins.map(([, version]) => version)).size !== 1) {
    console.error('\n❌ firebase versions out of sync:', Object.fromEntries(pins));
    process.exit(1);
  }
}

async function main(): Promise<void> {
  checkFirebasePinsInSync();

  const results: ComparisonResult[] = [];

  for (const pkg of packages) {
    checkFilesExist(
      pkg.firebaseSdkTypesPaths,
      `installed firebase-js-sdk type(s) for "${pkg.name}"`,
    );
    checkFilesExist(
      pkg.rnFirebaseModularFiles,
      `RN Firebase built types for "${pkg.name}" — run \`yarn build:all:build\` first`,
    );

    const sdkExports = parseModularFiles(pkg.firebaseSdkTypesPaths, []);
    const rnExports = parseModularFiles(
      pkg.rnFirebaseModularFiles,
      pkg.rnFirebaseSupportFiles,
    );

    results.push(compare(pkg.name, sdkExports, rnExports, pkg.config));
  }

  const hasFailures = printReport(results);
  process.exit(hasFailures ? 1 : 0);
}

main().catch(err => {
  console.error('\n❌ Unexpected error:', err);
  process.exit(1);
});
