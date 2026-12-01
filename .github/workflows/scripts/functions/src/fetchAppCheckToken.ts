/*
 *
 *  Testing tools for invertase/react-native-firebase use only.
 *
 *  Copyright (C) 2018-present Invertase Limited <oss@invertase.io>
 *
 *  See License file for more information.
 */

import { timingSafeEqual } from 'node:crypto';
import { getAppCheck } from 'firebase-admin/app-check';
import { defineSecret } from 'firebase-functions/params';
import { CallableRequest, HttpsError, onCall } from 'firebase-functions/v2/https';
import { E2E_TEST_FUNCTION_TIMEOUT_SECONDS } from './e2eCallOptions';
import { getAdminApp } from '.';

// Shared secret that callers must send as `data.secret`. This callable mints valid App Check
// tokens, so it must not be callable by anyone who only knows the URL and an app id.
// Set it with: firebase functions:secrets:set E2E_HELPER_SECRET
const e2eHelperSecret = defineSecret('E2E_HELPER_SECRET');

function secretMatches(provided: unknown, expected: string): boolean {
  if (typeof provided !== 'string' || expected.length === 0) {
    return false;
  }
  const providedBuffer = Buffer.from(provided);
  const expectedBuffer = Buffer.from(expected);
  return (
    providedBuffer.length === expectedBuffer.length &&
    timingSafeEqual(providedBuffer, expectedBuffer)
  );
}

// Note: this will only work in a live environment, not locally via the Firebase emulator.
export const fetchAppCheckTokenV2 = onCall(
  { timeoutSeconds: E2E_TEST_FUNCTION_TIMEOUT_SECONDS, secrets: [e2eHelperSecret] },
  async (req: CallableRequest<{ appId: string; secret?: string }>) => {
    if (!secretMatches(req.data?.secret, e2eHelperSecret.value())) {
      throw new HttpsError('permission-denied', 'Invalid or missing helper secret.');
    }
    const { appId } = req.data;
    if (typeof appId !== 'string' || appId.length === 0) {
      throw new HttpsError('invalid-argument', 'appId is required.');
    }
    const expireTimeMillis = Math.floor(Date.now() / 1000) + 60 * 60;
    getAdminApp();
    const result = await getAppCheck().createToken(appId);
    return { ...result, expireTimeMillis };
  },
);
