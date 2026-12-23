'use strict';

/**
 * The app's Jet client prints its suite title ("Jet tests on <platform>") once the
 * JS bundle has run and connected. If that never appears after launch-ready, the
 * app's JS did not load (for example the first Metro bundle request hit the 60s
 * NSURLSession timeout on a saturated host), and waiting out the full await-exit
 * stall window only burns the job budget before the same retry.
 */
const JET_TEST_PROGRESS_RE = /Jet tests on |^\s*\d+\)\s/m;

function hasJetTestProgress(output) {
  return JET_TEST_PROGRESS_RE.test(String(output || ''));
}

/**
 * Polls Jet output until test progress appears. Calls onStall once if none is
 * seen within timeoutMs; timeoutMs <= 0 disables the watch. Returns a function
 * that stops the watch.
 *
 * @param {{ getOutput: () => string, timeoutMs: number, pollMs?: number, onStall: (elapsedMs: number) => void, now?: () => number }} opts
 */
function startJetFirstProgressWatch({ getOutput, timeoutMs, pollMs = 5000, onStall, now = Date.now }) {
  if (!(timeoutMs > 0)) {
    return () => {};
  }
  const start = now();
  const timer = setInterval(() => {
    if (hasJetTestProgress(getOutput())) {
      clearInterval(timer);
      return;
    }
    const elapsed = now() - start;
    if (elapsed >= timeoutMs) {
      clearInterval(timer);
      onStall(elapsed);
    }
  }, pollMs);
  return () => clearInterval(timer);
}

module.exports = {
  hasJetTestProgress,
  startJetFirstProgressWatch,
};
