/*
 * Copyright (c) 2016-present Invertase Limited & Contributors
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this library except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *   http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 *
 */

import type { FirebaseApp } from '@react-native-firebase/app';
import type { CustomProvider, ReactNativeFirebaseAppCheckProvider } from '../providers';

export type {
  Unsubscribe,
  PartialObserver,
} from '@react-native-firebase/app/dist/module/types/common';
/**
 * The Firebase App Check service interface.
 *
 * @public
 */
export interface AppCheck {
  /**
   *  this `AppCheck` instance is associated with this FirebaseApp.
   */
  app: FirebaseApp;
}

/**
 * The token returned from an `AppCheckProvider`.
 * @public
 */
export interface AppCheckToken {
  /**
   * The token string in JWT format.
   */
  readonly token: string;
  /**
   * The local timestamp after which the token will expire.
   */
  readonly expireTimeMillis: number;
}

/**
 * Options for App Check initialization.
 * @public
 */
export interface AppCheckOptions {
  /**
   * The App Check provider to use. On Android and iOS, use a configured
   * `ReactNativeFirebaseAppCheckProvider` (or an object with `providerOptions`).
   * On other platforms (macOS, web), use a `CustomProvider`.
   */
  provider:
    | CustomProvider
    | ReactNativeFirebaseAppCheckProvider
    | ReactNativeFirebaseAppCheckProviderConfig;

  /**
   * If true, enables SDK to automatically refresh AppCheck token as needed.
   * On Android and iOS, if omitted (or not a boolean), it falls back to
   * firebase.json `app_check_token_auto_refresh`, then firebase.json
   * `app_data_collection_default_enabled`, then `true`.
   * On other platforms (macOS, web), this fallback is not applied.
   */
  isTokenAutoRefreshEnabled?: boolean;
}

/**
 * Function to get an App Check token through a custom provider service. This is for
 * "other" platform only, this is not supported on iOS and android.
 * @public
 */
export interface CustomProviderOptions {
  /**
   * Function to get an App Check token through a custom provider
   * service.
   */
  getToken: () => Promise<AppCheckToken>;
}

/**
 * Result returned by `getToken()`.
 * @public
 */
export interface AppCheckTokenResult {
  /**
   * The token string in JWT format.
   */
  readonly token: string;
}

/**
 * Callback invoked when the App Check token changes.
 * @public
 */
export type AppCheckTokenListener = (token: AppCheckTokenResult) => void;

/**
 * An App Check provider. On Android and iOS, use `ReactNativeFirebaseAppCheckProvider`;
 * on other platforms (macOS, web), use `CustomProvider`. For more on custom providers, see
 * https://firebase.google.com/docs/app-check/web-custom-provider
 * @public
 */
export interface AppCheckProvider {
  /**
   * Returns an AppCheck token.
   */
  getToken(): Promise<AppCheckToken>;
}

/**
 * Options for ReactNativeFirebaseAppCheckProvider.
 * @public
 */
export interface ReactNativeFirebaseAppCheckProviderOptions {
  /**
   * debug token to use, if any. Defaults to undefined, pre-configure tokens in firebase web console if needed
   */
  debugToken?: string;
}

/**
 * Options for ReactNativeFirebaseAppCheckProvider on web.
 * @deprecated Not read at runtime. On other platforms (macOS, web), use `CustomProvider`.
 * @public
 */
export interface ReactNativeFirebaseAppCheckProviderWebOptions extends ReactNativeFirebaseAppCheckProviderOptions {
  /**
   * The web provider to use, either `reCaptchaV3` or `reCaptchaEnterprise`, defaults to `reCaptchaV3`
   */
  provider?: 'debug' | 'reCaptchaV3' | 'reCaptchaEnterprise';

  /**
   * siteKey for use in web queries, defaults to `none`
   */
  siteKey?: string;
}

/**
 * Options for ReactNativeFirebaseAppCheckProvider on apple.
 * @public
 */
export interface ReactNativeFirebaseAppCheckProviderAppleOptions extends ReactNativeFirebaseAppCheckProviderOptions {
  /**
   * The apple provider to use, either `deviceCheck` or `appAttest`, or `appAttestWithDeviceCheckFallback`,
   * defaults to `DeviceCheck`. `appAttest` requires iOS 14+ or will fail, `appAttestWithDeviceCheckFallback`
   * will use `appAttest` where the device supports it (iOS 14 and later) and `deviceCheck` otherwise,
   * including earlier iOS versions and iPhone or iPad apps running on a Mac
   */
  provider?: 'debug' | 'deviceCheck' | 'appAttest' | 'appAttestWithDeviceCheckFallback';
}

/**
 * Options for ReactNativeFirebaseAppCheckProvider on android.
 * @public
 */
export interface ReactNativeFirebaseAppCheckProviderAndroidOptions extends ReactNativeFirebaseAppCheckProviderOptions {
  /**
   * The android provider to use, either `debug` or `playIntegrity`. default is `playIntegrity`.
   */
  provider?: 'debug' | 'playIntegrity';
}

/**
 * Platform-specific provider options configuration.
 * @public
 */
export type ReactNativeFirebaseAppCheckProviderOptionsMap = {
  /**
   * @deprecated Not read at runtime. On other platforms (macOS, web), use `CustomProvider`.
   */
  web?: ReactNativeFirebaseAppCheckProviderWebOptions;
  android?: ReactNativeFirebaseAppCheckProviderAndroidOptions;
  apple?: ReactNativeFirebaseAppCheckProviderAppleOptions;
  isTokenAutoRefreshEnabled?: boolean;
};

/**
 * Configuration object for ReactNativeFirebaseAppCheckProvider
 * that can be passed directly with providerOptions (for convenience in initialization).
 * The runtime accepts objects with providerOptions even if they don't have
 * getToken() and configure() methods.
 * @public
 */
export interface ReactNativeFirebaseAppCheckProviderConfig {
  providerOptions: ReactNativeFirebaseAppCheckProviderOptionsMap;
}
