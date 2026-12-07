'use strict';

const { startJetFirstProgressWatch } = require('./jetFirstProgressGuard');

const AWAIT_EXIT_STALL_RE = /awaiting-jet-exit stalled/;

/**
 * Wait for Jet to exit after launch-ready. Rejects with a retryable stall error
 * when Jet has not exited within stallMs, or when it shows no test output within
 * firstProgressMs (0 turns that check off). On any rejection Jet is killed with
 * ignoreExit set, so the caller's outer race keeps this error.
 *
 * @param {{ output: string, exitPromise: Promise<unknown>, killIgnoringExit: (reason: string) => Promise<void> }} jetSession
 * @param {{ stallMs: number, firstProgressMs: number, onStallDiagnostics?: (err: Error) => void }} opts
 */
async function awaitJetExitWithStallGuard(
  jetSession,
  { stallMs, firstProgressMs, onStallDiagnostics = () => {} },
) {
  let stallTimer;
  let stopFirstProgressWatch;
  const stallPromise = new Promise((_, reject) => {
    const rejectStall = message => {
      const err = new Error(message);
      err.jetOutput = jetSession.output;
      // Attempt 2 + iOS sim reboot via isRetryableE2eFailure / retryableAtJetLevel.
      err.retryableAtJetLevel = true;
      reject(err);
    };
    stallTimer = setTimeout(() => {
      rejectStall(
        `[rnfb-e2e] Jet awaiting-jet-exit stalled ${stallMs}ms after launch-ready — aborting cell`,
      );
    }, stallMs);
    stopFirstProgressWatch = startJetFirstProgressWatch({
      getOutput: () => jetSession.output,
      timeoutMs: firstProgressMs,
      onStall: elapsedMs => {
        rejectStall(
          `[rnfb-e2e] Jet awaiting-jet-exit stalled ${elapsedMs}ms after launch-ready with no test output (app JS likely failed to load) — aborting cell`,
        );
      },
    });
  });
  try {
    return await Promise.race([jetSession.exitPromise, stallPromise]);
  } catch (err) {
    const isAwaitExitStall = AWAIT_EXIT_STALL_RE.test(err?.message || '');
    if (isAwaitExitStall) {
      // Surface in detox-step.log even when Jest wraps the throw as "Jet tests failed!".
      console.error(err.message);
      onStallDiagnostics(err);
    }
    await jetSession.killIgnoringExit(isAwaitExitStall ? 'stall' : 'launch-retry');
    if (!err.jetOutput) {
      err.jetOutput = jetSession.output;
    }
    throw err;
  } finally {
    clearTimeout(stallTimer);
    if (stopFirstProgressWatch) {
      stopFirstProgressWatch();
    }
  }
}

module.exports = {
  awaitJetExitWithStallGuard,
};
