/*
 * Local e2e harness overrides (copy to harness.overrides.js — gitignored).
 *
 * Copy this file:
 *   cp tests/harness.overrides.example.js tests/harness.overrides.js
 *
 * Then edit harness.overrides.js for your local run. Never commit harness.overrides.js.
 *
 * Shape:
 *   {
 *     RNFBDebug?: boolean,   // true = verbose RNFB native/event logging; disables test retries
 *     modules?: string[],    // filter platformSupportedModules to this list (both Platform blocks)
 *     e2eHelperSecret?: string, // shared secret for the live fetchAppCheckTokenV2 helper; only the
 *                               // macOS ("other") App Check tests use it, and they skip without it.
 *                               // Local fetch+merge: okf-bundle/testing/agent-command-policy.md#app-check-e2e-helper-secret
 *   }
 *
 * Example — app package only, debug on:
 *   module.exports = {
 *     RNFBDebug: true,
 *     modules: ['app'],
 *   };
 *
 * Omit a field (or export {}) to keep committed defaults for that field.
 */

module.exports = {};
