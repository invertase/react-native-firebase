import { afterEach, beforeEach, describe, expect, it, jest } from '@jest/globals';

import {
  getMessaging,
  isDeviceRegisteredForRemoteMessages,
  registerDeviceForRemoteMessages,
  unregisterDeviceForRemoteMessages,
} from '../lib';
import { SharedEventEmitter } from '@react-native-firebase/app/dist/module/internal';

jest.mock('@react-native-firebase/app/dist/module/common', () => {
  const actualCommon = jest.requireActual('@react-native-firebase/app/dist/module/common');
  return Object.assign({}, actualCommon, { isIOS: true, isAndroid: false });
});

type MessagingInternals = ReturnType<typeof getMessaging> & {
  _nativeModule: Record<string, unknown>;
  _isRegisteredForRemoteNotifications: boolean;
};

const REGISTRATION_CHANGED = 'messaging_remote_notifications_registration_changed';

function deferred(): { promise: Promise<void>; resolve: () => void } {
  let resolve!: () => void;
  const promise = new Promise<void>(r => {
    resolve = r;
  });
  return { promise, resolve };
}

describe('Messaging iOS registration state', function () {
  let messaging: MessagingInternals;
  let nativeRegister: ReturnType<typeof deferred>;
  let nativeUnregister: ReturnType<typeof deferred>;

  beforeEach(function () {
    jest.spyOn(console, 'warn').mockImplementation(() => undefined);
    nativeRegister = deferred();
    nativeUnregister = deferred();
    messaging = getMessaging() as MessagingInternals;
    messaging._nativeModule = {
      registerForRemoteNotifications: jest.fn(() => nativeRegister.promise),
      unregisterForRemoteNotifications: jest.fn(() => nativeUnregister.promise),
    };
    messaging._isRegisteredForRemoteNotifications = false;
  });

  afterEach(function () {
    jest.restoreAllMocks();
  });

  it('follows native registration events', function () {
    SharedEventEmitter.emit(REGISTRATION_CHANGED, { isRegistered: true });
    expect(isDeviceRegisteredForRemoteMessages(messaging)).toBe(true);

    SharedEventEmitter.emit(REGISTRATION_CHANGED, { isRegistered: false });
    expect(isDeviceRegisteredForRemoteMessages(messaging)).toBe(false);
  });

  it('sets the value from register and unregister when no event arrives', async function () {
    const registering = registerDeviceForRemoteMessages(messaging);
    nativeRegister.resolve();
    await registering;
    expect(isDeviceRegisteredForRemoteMessages(messaging)).toBe(true);

    const unregistering = unregisterDeviceForRemoteMessages(messaging);
    nativeUnregister.resolve();
    await unregistering;
    expect(isDeviceRegisteredForRemoteMessages(messaging)).toBe(false);
  });

  it('keeps an event that arrives while register is pending', async function () {
    const registering = registerDeviceForRemoteMessages(messaging);
    SharedEventEmitter.emit(REGISTRATION_CHANGED, { isRegistered: true });
    SharedEventEmitter.emit(REGISTRATION_CHANGED, { isRegistered: false });
    nativeRegister.resolve();
    await registering;

    expect(isDeviceRegisteredForRemoteMessages(messaging)).toBe(false);
  });

  it('keeps an event that arrives while unregister is pending', async function () {
    const unregistering = unregisterDeviceForRemoteMessages(messaging);
    SharedEventEmitter.emit(REGISTRATION_CHANGED, { isRegistered: true });
    nativeUnregister.resolve();
    await unregistering;

    expect(isDeviceRegisteredForRemoteMessages(messaging)).toBe(true);
  });
});
