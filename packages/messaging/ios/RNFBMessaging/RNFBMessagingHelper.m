/**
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

#if __has_include(<Firebase/Firebase.h>)
#import <Firebase/Firebase.h>
#elif __has_include(<FirebaseMessaging/FirebaseMessaging.h>)
#import <FirebaseCore/FirebaseCore.h>
#import <FirebaseMessaging/FirebaseMessaging.h>
#else
@import FirebaseCore;
@import FirebaseMessaging;
#endif

#import <RNFBApp/RNFBRCTEventEmitter.h>
#import <RNFBApp/RNFBSharedUtils.h>
#import <React/RCTConvert.h>
#import <React/RCTUtils.h>
#import <UIKit/UIKit.h>

#import "RNFBMessagingHelper.h"
#import "RNFBMessagingSerializer.h"

static BOOL sRegisteredForRemoteNotifications = NO;

@implementation RNFBMessagingHelper

+ (BOOL)isRegisteredForRemoteNotificationsCached {
  @synchronized(self) {
    return sRegisteredForRemoteNotifications;
  }
}

+ (void)setRegisteredForRemoteNotificationsCached:(BOOL)registered {
  BOOL changed = NO;
  @synchronized(self) {
    changed = sRegisteredForRemoteNotifications != registered;
    sRegisteredForRemoteNotifications = registered;
  }
  // One event stream carries both transitions, so JS applies them in native order.
  if (changed) {
    [[RNFBRCTEventEmitter shared]
        sendEventWithName:@"messaging_remote_notifications_registration_changed"
                     body:@{@"isRegistered" : @(registered)}];
  }
}

+ (void)didRegisterForRemoteNotifications {
  [self setRegisteredForRemoteNotificationsCached:YES];
}

+ (BOOL)isRegisteredForRemoteNotifications {
  __block BOOL registered = NO;
  RCTUnsafeExecuteOnMainQueueSync(^{
    UIApplication *application = RCTSharedApplication();
    registered = application != nil && [application isRegisteredForRemoteNotifications];
  });
  return registered;
}

+ (void)unregisterForRemoteNotificationsOnMain {
  RCTUnsafeExecuteOnMainQueueSync(^{
    UIApplication *application = RCTSharedApplication();
    if (application != nil) {
      [application unregisterForRemoteNotifications];
    }
    // Cleared on the main queue, where didRegisterForRemoteNotificationsWithDeviceToken also runs,
    // so a registration callback cannot land between the UIKit call and the clear.
    [self setRegisteredForRemoteNotificationsCached:NO];
  });
}

+ (BOOL)isApplicationInBackground {
  __block BOOL background = NO;
  RCTUnsafeExecuteOnMainQueueSync(^{
    UIApplication *application = RCTSharedApplication();
    background = application != nil && application.applicationState == UIApplicationStateBackground;
  });
  return background;
}

+ (BOOL)isAutoInitEnabled {
  return [FIRMessaging messaging].autoInitEnabled;
}

+ (void)setAutoInitEnabled:(BOOL)enabled
                   resolve:(RCTPromiseResolveBlock)resolve
                    reject:(RCTPromiseRejectBlock)reject {
  @try {
    [FIRMessaging messaging].autoInitEnabled = enabled;
  } @catch (NSException *exception) {
    return [RNFBSharedUtils rejectPromiseWithExceptionDict:reject exception:exception];
  }

  return resolve([NSNull null]);
}

+ (void)getTokenWithSenderId:(NSString *)senderId
                     resolve:(RCTPromiseResolveBlock)resolve
                      reject:(RCTPromiseRejectBlock)reject {
  // Gate on the APNs token, as Firebase does, instead of -isRegisteredForRemoteNotifications:
  // that read blocks the main queue on a synchronous XPC call.
  NSData *apnsToken = [FIRMessaging messaging].APNSToken;
  if (apnsToken == nil) {
    [RNFBSharedUtils
        rejectPromiseWithUserInfo:reject
                         userInfo:(NSMutableDictionary *)@{
                           @"code" : @"unregistered",
                           @"message" : @"No APNs token is available. Register for remote "
                                        @"messages or call setAPNSToken before calling getToken.",
                         }];
    return;
  }

  [[FIRMessaging messaging]
      retrieveFCMTokenForSenderID:senderId
                       completion:^(NSString *_Nullable token, NSError *_Nullable error) {
                         if (error) {
                           [RNFBSharedUtils rejectPromiseWithNSError:reject error:error];
                         } else {
                           resolve(token);
                         }
                       }];
}

+ (void)deleteTokenWithSenderId:(NSString *)senderId
                        resolve:(RCTPromiseResolveBlock)resolve
                         reject:(RCTPromiseRejectBlock)reject {
  [[FIRMessaging messaging] deleteFCMTokenForSenderID:senderId
                                           completion:^(NSError *_Nullable error) {
                                             if (error) {
                                               [RNFBSharedUtils rejectPromiseWithNSError:reject
                                                                                   error:error];
                                             } else {
                                               resolve([NSNull null]);
                                             }
                                           }];
}

+ (void)getAPNSToken:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  NSData *apnsToken = [FIRMessaging messaging].APNSToken;
  if (apnsToken) {
    resolve([RNFBMessagingSerializer APNSTokenFromNSData:apnsToken]);
  } else {
#if TARGET_IPHONE_SIMULATOR
#if !TARGET_CPU_ARM64
    DLog(@"RNFBMessaging getAPNSToken - Simulator without APNS support "
         @"detected, with no token "
         @"set. Use setAPNSToken with an arbitrary string if needed for "
         @"testing.") resolve([NSNull null]);
    return;
#endif
    DLog(@"RNFBMessaging getAPNSToken - ARM64 Simulator detected, but no APNS "
         @"token available. "
         @"APNS token may be possible. macOS13+ / iOS16+ / M1 mac required for "
         @"assumption to be "
         @"valid. "
         @"Use setAPNSToken in testing if needed.");
#endif
    if (![self isRegisteredForRemoteNotifications]) {
      [RNFBSharedUtils
          rejectPromiseWithUserInfo:reject
                           userInfo:(NSMutableDictionary *)@{
                             @"code" : @"unregistered",
                             @"message" : @"You must be registered for remote "
                                          @"messages before "
                                          @"calling getAPNSToken, see "
                                          @"registerDeviceForRemoteMessages(getMessaging()).",
                           }];
      return;
    }
    resolve([NSNull null]);
  }
}

+ (void)setAPNSToken:(NSString *)token
                type:(NSString *)type
             resolve:(RCTPromiseResolveBlock)resolve
              reject:(RCTPromiseRejectBlock)reject {
  FIRMessagingAPNSTokenType tokenType = FIRMessagingAPNSTokenTypeUnknown;
  if (type != nil && [@"prod" isEqualToString:type]) {
    tokenType = FIRMessagingAPNSTokenTypeProd;
  } else if (type != nil && [@"sandbox" isEqualToString:type]) {
    tokenType = FIRMessagingAPNSTokenTypeSandbox;
  }

  NSData *tokenData = [RNFBMessagingSerializer APNSTokenDataFromNSString:token];
  if (tokenData == nil) {
    [RNFBSharedUtils
        rejectPromiseWithUserInfo:reject
                         userInfo:[@{
                           @"code" : @"invalid-apns-token",
                           @"message" : @"APNs token must be a non-empty, even-length hexadecimal "
                                        @"string."
                         } mutableCopy]];
    return;
  }

  [[FIRMessaging messaging] setAPNSToken:tokenData type:tokenType];
  resolve([NSNull null]);
}

+ (void)subscribeToTopic:(NSString *)topic
                 resolve:(RCTPromiseResolveBlock)resolve
                  reject:(RCTPromiseRejectBlock)reject {
  [[FIRMessaging messaging] subscribeToTopic:topic
                                  completion:^(NSError *error) {
                                    if (error) {
                                      [RNFBSharedUtils rejectPromiseWithNSError:reject error:error];
                                    } else {
                                      resolve(nil);
                                    }
                                  }];
}

+ (void)unsubscribeFromTopic:(NSString *)topic
                     resolve:(RCTPromiseResolveBlock)resolve
                      reject:(RCTPromiseRejectBlock)reject {
  [[FIRMessaging messaging] unsubscribeFromTopic:topic
                                      completion:^(NSError *error) {
                                        if (error) {
                                          [RNFBSharedUtils rejectPromiseWithNSError:reject
                                                                              error:error];
                                        } else {
                                          resolve(nil);
                                        }
                                      }];
}

+ (BOOL)isInstallationIdEnabled {
  return [FIRMessaging messaging].isInstallationIdEnabled;
}

+ (void)registerWithResolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  [[FIRMessaging messaging] registerWithCompletion:^(NSError *_Nullable error) {
    if (error) {
      [RNFBSharedUtils rejectPromiseWithNSError:reject error:error];
    } else {
      resolve([NSNull null]);
    }
  }];
}

+ (void)unregisterWithResolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject {
  [[FIRMessaging messaging] unregisterWithCompletion:^(NSError *_Nullable error) {
    if (error) {
      [RNFBSharedUtils rejectPromiseWithNSError:reject error:error];
    } else {
      resolve([NSNull null]);
    }
  }];
}

@end
