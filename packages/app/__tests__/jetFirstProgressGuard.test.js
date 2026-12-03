const fs = require('fs');
const path = require('path');

const {
  hasJetTestProgress,
  startJetFirstProgressWatch,
} = require('../../../tests/e2e/jetFirstProgressGuard');

const repoRoot = path.resolve(__dirname, '../../..');

const JET_PRELUDE_ONLY = [
  '  timeout: 420000,',
  '[rnfb-e2e] ios Jet port=8090',
  '[🟩] Jet remote server listening at "ws://0.0.0.0:8090".',
  '[jet-control] deferring server.run until POST /launch-ready',
  '[jet-control] orchestrate-state=launch-pending',
].join('\n');

describe('jetFirstProgressGuard', function () {
  beforeEach(function () {
    jest.useFakeTimers();
  });

  afterEach(function () {
    jest.useRealTimers();
  });

  it('detects the Jet suite title and numbered failures as progress', function () {
    expect(hasJetTestProgress(`${JET_PRELUDE_ONLY}\nJet tests on ios\n`)).toBe(true);
    expect(hasJetTestProgress('  1) app\n')).toBe(true);
  });

  it('NEGATIVE: Jet server prelude without a client is not progress', function () {
    expect(hasJetTestProgress(JET_PRELUDE_ONLY)).toBe(false);
    expect(hasJetTestProgress('')).toBe(false);
    expect(hasJetTestProgress(undefined)).toBe(false);
  });

  it('fires onStall once when no test output appears within the window', function () {
    let now = 0;
    const onStall = jest.fn();
    startJetFirstProgressWatch({
      getOutput: () => JET_PRELUDE_ONLY,
      timeoutMs: 300000,
      pollMs: 5000,
      onStall,
      now: () => now,
    });
    now = 295000;
    jest.advanceTimersByTime(295000);
    expect(onStall).not.toHaveBeenCalled();
    now = 300000;
    jest.advanceTimersByTime(5000);
    expect(onStall).toHaveBeenCalledTimes(1);
    expect(onStall).toHaveBeenCalledWith(300000);
    now = 900000;
    jest.advanceTimersByTime(600000);
    expect(onStall).toHaveBeenCalledTimes(1);
  });

  it('NEGATIVE: does not fire once the app connects and Jet prints its title', function () {
    let now = 0;
    let output = JET_PRELUDE_ONLY;
    const onStall = jest.fn();
    startJetFirstProgressWatch({
      getOutput: () => output,
      timeoutMs: 300000,
      pollMs: 5000,
      onStall,
      now: () => now,
    });
    now = 5000;
    output += '\nJet tests on ios\n';
    jest.advanceTimersByTime(5000);
    now = 900000;
    output = JET_PRELUDE_ONLY;
    jest.advanceTimersByTime(900000);
    expect(onStall).not.toHaveBeenCalled();
  });

  it('NEGATIVE: the returned stop function cancels the watch', function () {
    let now = 0;
    const onStall = jest.fn();
    const stop = startJetFirstProgressWatch({
      getOutput: () => JET_PRELUDE_ONLY,
      timeoutMs: 300000,
      pollMs: 5000,
      onStall,
      now: () => now,
    });
    stop();
    now = 900000;
    jest.advanceTimersByTime(900000);
    expect(onStall).not.toHaveBeenCalled();
  });

  it('firebase.test.js stall guard starts and stops the first-progress watch with a retryable stall message', function () {
    const src = fs.readFileSync(path.join(repoRoot, 'tests/e2e/firebase.test.js'), 'utf8');
    const guardStart = src.indexOf('async function awaitJetExitWithStallGuard');
    const guardEnd = src.indexOf('async function killJetForLaunchRetry');
    expect(guardStart).toBeGreaterThan(-1);
    expect(guardEnd).toBeGreaterThan(guardStart);
    const guardBody = src.slice(guardStart, guardEnd);
    expect(src).toMatch(/require\('\.\/jetFirstProgressGuard'\)/);
    expect(guardBody).toMatch(/firstProgressMs = jetFirstProgressTimeoutMs\(\)/);
    expect(guardBody).toMatch(/startJetFirstProgressWatch\(/);
    expect(guardBody).toMatch(/stopFirstProgressWatch\(\)/);
    expect(guardBody).toMatch(
      /awaiting-jet-exit stalled \$\{elapsedMs\}ms after launch-ready with no test output/,
    );
    expect(guardBody).toMatch(/err\.retryableAtJetLevel = true/);
  });
});
