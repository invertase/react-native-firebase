const { awaitJetExitWithStallGuard } = require('../../../tests/e2e/jetExitStallGuard');

function fakeJetSession(output = '') {
  let resolveExit;
  let rejectExit;
  const session = {
    output,
    exitPromise: new Promise((resolve, reject) => {
      resolveExit = resolve;
      rejectExit = reject;
    }),
    killIgnoringExit: jest.fn(async () => {}),
  };
  return { session, resolveExit, rejectExit };
}

async function settle(promise) {
  try {
    return { value: await promise };
  } catch (error) {
    return { error };
  }
}

describe('awaitJetExitWithStallGuard', function () {
  let consoleError;

  beforeEach(function () {
    jest.useFakeTimers();
    consoleError = jest.spyOn(console, 'error').mockImplementation(() => {});
  });

  afterEach(function () {
    consoleError.mockRestore();
    jest.useRealTimers();
  });

  it('rejects as a retryable stall when no test output appears within firstProgressMs', async function () {
    const { session } = fakeJetSession(
      '[jet-control] deferring server.run until POST /launch-ready',
    );
    const onStallDiagnostics = jest.fn();
    const result = settle(
      awaitJetExitWithStallGuard(session, {
        stallMs: 1200000,
        firstProgressMs: 300000,
        onStallDiagnostics,
      }),
    );
    await jest.advanceTimersByTimeAsync(305000);
    const { error } = await result;
    expect(error.message).toMatch(
      /awaiting-jet-exit stalled \d+ms after launch-ready with no test output/,
    );
    expect(error.retryableAtJetLevel).toBe(true);
    expect(onStallDiagnostics).toHaveBeenCalledWith(error);
    expect(session.killIgnoringExit).toHaveBeenCalledWith('stall');
    expect(jest.getTimerCount()).toBe(0);
  });

  it('NEGATIVE: once Jet prints its title, only the overall stall window applies', async function () {
    const { session } = fakeJetSession('Jet tests on ios\n');
    const result = settle(
      awaitJetExitWithStallGuard(session, { stallMs: 1200000, firstProgressMs: 300000 }),
    );
    await jest.advanceTimersByTimeAsync(900000);
    expect(session.killIgnoringExit).not.toHaveBeenCalled();
    await jest.advanceTimersByTimeAsync(300000);
    const { error } = await result;
    expect(error.message).toBe(
      '[rnfb-e2e] Jet awaiting-jet-exit stalled 1200000ms after launch-ready — aborting cell',
    );
    expect(error.retryableAtJetLevel).toBe(true);
    expect(session.killIgnoringExit).toHaveBeenCalledWith('stall');
  });

  it('NEGATIVE: firstProgressMs 0 (non-iOS) never aborts early', async function () {
    const { session } = fakeJetSession('');
    const result = settle(
      awaitJetExitWithStallGuard(session, { stallMs: 1200000, firstProgressMs: 0 }),
    );
    await jest.advanceTimersByTimeAsync(1199000);
    expect(session.killIgnoringExit).not.toHaveBeenCalled();
    await jest.advanceTimersByTimeAsync(1000);
    const { error } = await result;
    expect(error.message).toMatch(/stalled 1200000ms after launch-ready — aborting cell/);
  });

  it('resolves with the Jet exit and clears both timers when Jet exits first', async function () {
    const { session, resolveExit } = fakeJetSession('');
    const result = settle(
      awaitJetExitWithStallGuard(session, { stallMs: 1200000, firstProgressMs: 300000 }),
    );
    await jest.advanceTimersByTimeAsync(10000);
    resolveExit(0);
    const { value, error } = await result;
    expect(error).toBeUndefined();
    expect(value).toBe(0);
    expect(jest.getTimerCount()).toBe(0);
    expect(session.killIgnoringExit).not.toHaveBeenCalled();
  });

  it('kills for launch-retry and rethrows when Jet exits with an error', async function () {
    const { session, rejectExit } = fakeJetSession('Jet tests on ios\n');
    const onStallDiagnostics = jest.fn();
    const result = settle(
      awaitJetExitWithStallGuard(session, {
        stallMs: 1200000,
        firstProgressMs: 300000,
        onStallDiagnostics,
      }),
    );
    rejectExit(new Error('Jet tests failed!'));
    const { error } = await result;
    expect(error.message).toBe('Jet tests failed!');
    expect(error.jetOutput).toBe('Jet tests on ios\n');
    expect(onStallDiagnostics).not.toHaveBeenCalled();
    expect(session.killIgnoringExit).toHaveBeenCalledWith('launch-retry');
    expect(jest.getTimerCount()).toBe(0);
  });
});
