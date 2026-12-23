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
#import <GoogleUtilities/GULAppDelegateSwizzler.h>
#import <UserNotifications/UserNotifications.h>
#import <objc/runtime.h>

#import <RNFBApp/RNFBRCTEventEmitter.h>
#import <RNFBApp/RNFBSharedUtils.h>
#import <React/RCTConvert.h>

#import "RNFBMessaging+AppDelegatePrivate.h"
#import "RNFBMessagingSerializer.h"

// One background message delivery: its completion handler, background task and timeout.
@interface RNFBMessagingBackgroundDelivery : NSObject
@property(nonatomic, copy, nullable) void (^completionHandler)(UIBackgroundFetchResult);
@property(nonatomic, assign) UIBackgroundTaskIdentifier backgroundTaskId;
// The `messageId` JS receives, and passes back to completeNotificationProcessing.
@property(nonatomic, copy, nullable) NSString *messageId;
// Its event went to JS, so JS will call completeNotificationProcessing once for it.
@property(nonatomic, assign) BOOL emitted;
@end

@implementation RNFBMessagingBackgroundDelivery
@end

@implementation RNFBMessagingAppDelegate {
  // Only touched on the main thread.
  NSMutableArray<RNFBMessagingBackgroundDelivery *> *_pendingBackgroundDeliveries;
}

+ (instancetype)sharedInstance {
  static dispatch_once_t once;
  __strong static RNFBMessagingAppDelegate *sharedInstance;
  dispatch_once(&once, ^{
    sharedInstance = [[RNFBMessagingAppDelegate alloc] init];
    sharedInstance.conditionBackgroundMessageHandlerSet = [[NSCondition alloc] init];
    sharedInstance.backgroundMessageHandlerSet = NO;
    sharedInstance.backgroundDeliveryTimeout = 25;
  });
  return sharedInstance;
}

- (void)observe {
  static dispatch_once_t once;
  __weak RNFBMessagingAppDelegate *weakSelf = self;
  dispatch_once(&once, ^{
    RNFBMessagingAppDelegate *strongSelf = weakSelf;

    [GULAppDelegateSwizzler registerAppDelegateInterceptor:strongSelf];
    [GULAppDelegateSwizzler proxyOriginalDelegateIncludingAPNSMethods];

    SEL didReceiveRemoteNotificationWithCompletionSEL =
        NSSelectorFromString(@"application:didReceiveRemoteNotification:fetchCompletionHandler:");
    if ([[GULAppDelegateSwizzler sharedApplication].delegate
            respondsToSelector:didReceiveRemoteNotificationWithCompletionSEL]) {
      // noop - user has own implementation of this method in their AppDelegate, this
      // means GULAppDelegateSwizzler will have already replaced it with a donor method
    } else {
      // add our own donor implementation of
      // application:didReceiveRemoteNotification:fetchCompletionHandler:
      Method donorMethod = class_getInstanceMethod(object_getClass(strongSelf),
                                                   didReceiveRemoteNotificationWithCompletionSEL);
      class_addMethod(object_getClass([GULAppDelegateSwizzler sharedApplication].delegate),
                      didReceiveRemoteNotificationWithCompletionSEL,
                      method_getImplementation(donorMethod), method_getTypeEncoding(donorMethod));
    }
  });
}

// used to signal that a javascript handler for background messages is set
- (void)signalBackgroundMessageHandlerSet {
  RNFBMessagingAppDelegate *sharedInstance = [RNFBMessagingAppDelegate sharedInstance];
  [sharedInstance.conditionBackgroundMessageHandlerSet lock];
  DLog(@"signalBackgroundMessageHandlerSet sharedInstance.backgroundMessageHandlerSet was %@",
       sharedInstance.backgroundMessageHandlerSet ? @"YES" : @"NO");
  sharedInstance.backgroundMessageHandlerSet = YES;
  [sharedInstance.conditionBackgroundMessageHandlerSet broadcast];
  [sharedInstance.conditionBackgroundMessageHandlerSet unlock];
}

// used to temporarily store a promise instance to resolve calls to `registerForRemoteNotifications`
- (NSUInteger)beginRegisterPromiseResolve:(RCTPromiseResolveBlock)resolve
                         andPromiseReject:(RCTPromiseRejectBlock)reject {
  RCTPromiseRejectBlock supersededReject = nil;
  NSUInteger generation = 0;
  @synchronized(self) {
    supersededReject = _registerPromiseRejecter;
    _registerPromiseResolver = resolve;
    _registerPromiseRejecter = reject;
    _registerPromiseGeneration += 1;
    generation = _registerPromiseGeneration;
  }
  if (supersededReject != nil) {
    [RNFBSharedUtils rejectPromiseWithUserInfo:supersededReject
                                      userInfo:[@{
                                        @"code" : @"registration-superseded",
                                        @"message" : @"registerDeviceForRemoteMessages was "
                                                     @"called again before the previous "
                                                     @"APNs registration attempt settled."
                                      } mutableCopy]];
  }
  return generation;
}

- (BOOL)claimPendingRegisterPromiseGeneration:(NSUInteger)generation
                                      resolve:(RCTPromiseResolveBlock _Nullable *_Nonnull)outResolve
                                       reject:(RCTPromiseRejectBlock _Nullable *_Nonnull)outReject {
  @synchronized(self) {
    if (generation == 0 || generation != _registerPromiseGeneration ||
        (_registerPromiseResolver == nil && _registerPromiseRejecter == nil)) {
      if (outResolve != NULL) {
        *outResolve = nil;
      }
      if (outReject != NULL) {
        *outReject = nil;
      }
      return NO;
    }
    if (outResolve != NULL) {
      *outResolve = _registerPromiseResolver;
    }
    if (outReject != NULL) {
      *outReject = _registerPromiseRejecter;
    }
    _registerPromiseResolver = nil;
    _registerPromiseRejecter = nil;
    // Bump generation so a late duplicate timeout/callback cannot reclaim.
    _registerPromiseGeneration += 1;
    return YES;
  }
}

- (BOOL)claimPendingRegisterPromiseResolve:(RCTPromiseResolveBlock _Nullable *_Nonnull)outResolve
                                    reject:(RCTPromiseRejectBlock _Nullable *_Nonnull)outReject {
  @synchronized(self) {
    if (_registerPromiseResolver == nil && _registerPromiseRejecter == nil) {
      if (outResolve != NULL) {
        *outResolve = nil;
      }
      if (outReject != NULL) {
        *outReject = nil;
      }
      return NO;
    }
    if (outResolve != NULL) {
      *outResolve = _registerPromiseResolver;
    }
    if (outReject != NULL) {
      *outReject = _registerPromiseRejecter;
    }
    _registerPromiseResolver = nil;
    _registerPromiseRejecter = nil;
    _registerPromiseGeneration += 1;
    return YES;
  }
}

#pragma mark -
#pragma mark AppDelegate Methods

// called when `registerForRemoteNotifications` completes successfully
- (void)application:(UIApplication *)application
    didRegisterForRemoteNotificationsWithDeviceToken:(NSData *)deviceToken {
  // DEBUG is not the signed aps-environment. Unknown makes Firebase Messaging
  // read it from the provisioning profile.
  [[FIRMessaging messaging] setAPNSToken:deviceToken type:FIRMessagingAPNSTokenTypeUnknown];

  RCTPromiseResolveBlock resolve = nil;
  RCTPromiseRejectBlock reject = nil;
  if ([self claimPendingRegisterPromiseResolve:&resolve reject:&reject] && resolve != nil) {
    resolve(@(
        [RCTConvert BOOL:@([UIApplication sharedApplication].isRegisteredForRemoteNotifications)]));
  }
}

// called when `registerForRemoteNotifications` fails to complete
- (void)application:(UIApplication *)application
    didFailToRegisterForRemoteNotificationsWithError:(NSError *)error {
  RCTPromiseResolveBlock resolve = nil;
  RCTPromiseRejectBlock reject = nil;
  if ([self claimPendingRegisterPromiseResolve:&resolve reject:&reject] && reject != nil) {
    [RNFBSharedUtils rejectPromiseWithNSError:reject error:error];
  }
}

- (void)application:(UIApplication *)application
    didReceiveRemoteNotification:(NSDictionary *)userInfo
          fetchCompletionHandler:(void (^)(UIBackgroundFetchResult result))completionHandler {
#if __has_include(<FirebaseAuth/FirebaseAuth.h>)

  for (id appId in [FIRApp allApps]) {
    FIRApp *app = [[FIRApp allApps] objectForKey:appId];
    if ([[FIRAuth authWithApp:app] canHandleNotification:userInfo]) {
      DLog(@"didReceiveRemoteNotification Firebase Auth handled the notification with instance: %@",
           app.name);
      completionHandler(UIBackgroundFetchResultNoData);
      return;
    }
  }

  // If the notification is a probe notification, always call the completion
  // handler with UIBackgroundFetchResultNoData.
  //
  // This fixes a race condition between `FIRAuth/didReceiveRemoteNotification` and this
  // module causing detox to hang when `FIRAuth/didReceiveRemoteNotification` is called first.
  // see
  // https://stackoverflow.com/questions/72044950/detox-tests-hang-with-pending-items-on-dispatch-queue/72989494
  NSDictionary *data = userInfo[@"com.google.firebase.auth"];
  if ([data isKindOfClass:[NSString class]]) {
    // Deserialize in case the data is a JSON string.
    NSData *JSONData = [((NSString *)data) dataUsingEncoding:NSUTF8StringEncoding];
    data = [NSJSONSerialization JSONObjectWithData:JSONData options:0 error:NULL];
  }
  if ([data isKindOfClass:[NSDictionary class]] && data[@"warning"]) {
    completionHandler(UIBackgroundFetchResultNoData);
    return;
  }
#endif

  [[NSNotificationCenter defaultCenter]
      postNotificationName:@"RNFBMessagingDidReceiveRemoteNotification"
                    object:userInfo];

  if (userInfo[@"gcm.message_id"]) {
    DLog(@"didReceiveRemoteNotification gcm.message_id was present %@", userInfo);

    // `self` is the host app delegate when this method was added to it as a donor in `observe`.
    RNFBMessagingAppDelegate *sharedInstance = [RNFBMessagingAppDelegate sharedInstance];
    if ([UIApplication sharedApplication].applicationState == UIApplicationStateBackground) {
      [sharedInstance deliverToBackgroundHandler:userInfo
                                     application:application
                               completionHandler:completionHandler];
    } else {
      // iOS may hold back the content-available delivery of a push it already presented while the
      // app was suspended or terminated, and hand it over as the app comes to the foreground
      // (usually while Inactive, possibly once Active).
      [sharedInstance
          wasPresentedBeforeForegroundEntry:userInfo
                                 completion:^(BOOL presentedBeforeForegroundEntry) {
                                   dispatch_async(dispatch_get_main_queue(), ^{
                                     if (presentedBeforeForegroundEntry) {
                                       [sharedInstance
                                           deliverToBackgroundHandler:userInfo
                                                          application:application
                                                    completionHandler:completionHandler];
                                     } else {
                                       [sharedInstance deliverToForeground:userInfo
                                                         completionHandler:completionHandler];
                                     }
                                   });
                                 }];
    }
  } else {
    completionHandler(UIBackgroundFetchResultNoData);
  }
}

- (void)deliverToForeground:(NSDictionary *)userInfo
          completionHandler:(void (^)(UIBackgroundFetchResult result))completionHandler {
  DLog(@"didReceiveRemoteNotification while app was in foreground");
  [[RNFBRCTEventEmitter shared]
      sendEventWithName:@"messaging_message_received"
                   body:[RNFBMessagingSerializer remoteMessageUserInfoToDict:userInfo]];
  completionHandler(UIBackgroundFetchResultNoData);
}

- (void)wasPresentedBeforeForegroundEntry:(NSDictionary *)userInfo
                               completion:
                                   (void (^)(BOOL presentedBeforeForegroundEntry))completion {
  NSDate *foregroundEntryDate = self.foregroundEntryDate;
  id messageId = userInfo[@"gcm.message_id"];
  id aps = userInfo[@"aps"];
  BOOL hasAlert = [aps isKindOfClass:[NSDictionary class]] && aps[@"alert"] != nil;
  // Only a message with an alert can have been displayed.
  if (foregroundEntryDate == nil || messageId == nil || !hasAlert) {
    completion(NO);
    return;
  }
  [[UNUserNotificationCenter currentNotificationCenter]
      getDeliveredNotificationsWithCompletionHandler:^(NSArray<UNNotification *> *notifications) {
        for (UNNotification *notification in notifications) {
          if ([notification.request.content.userInfo[@"gcm.message_id"] isEqual:messageId] &&
              [notification.date compare:foregroundEntryDate] == NSOrderedAscending) {
            completion(YES);
            return;
          }
        }
        completion(NO);
      }];
}

- (void)deliverToBackgroundHandler:(NSDictionary *)userInfo
                       application:(UIApplication *)application
                 completionHandler:(void (^)(UIBackgroundFetchResult result))completionHandler {
  RNFBMessagingAppDelegate *sharedInstance = [RNFBMessagingAppDelegate sharedInstance];
  NSDictionary *body = [RNFBMessagingSerializer remoteMessageUserInfoToDict:userInfo];
  RNFBMessagingBackgroundDelivery *delivery =
      [sharedInstance beginBackgroundDelivery:completionHandler application:application];
  id messageId = body[@"messageId"];
  delivery.messageId = [messageId isKindOfClass:[NSString class]] ? messageId : nil;
  NSTimeInterval handlerWaitTimeout = sharedInstance.backgroundDeliveryTimeout;

  [sharedInstance.conditionBackgroundMessageHandlerSet lock];
  @try {
    DLog(@"didReceiveRemoteNotification sharedInstance.backgroundMessageHandlerSet = %@",
         sharedInstance.backgroundMessageHandlerSet ? @"YES" : @"NO");
    if (sharedInstance.backgroundMessageHandlerSet) {
      // Normal path, backgroundMessageHandlerSet has already been set, queue the notification
      // for immediate delivery
      dispatch_async(dispatch_get_main_queue(), ^{
        [sharedInstance markBackgroundDeliveryEmitted:delivery];
        [[RNFBRCTEventEmitter shared] sendEventWithName:@"messaging_message_received_background"
                                                   body:body];
      });
      DLog(@"didReceiveRemoteNotification without waiting for backgroundMessageHandlerSet to "
           @"be set");
    } else {
      // This spin needs to be on a background/concurrent queue to await the setup of
      // backgroundMessageHandlerSet and not block the main thread
      dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        // Reaquire the lock in this new closure
        [sharedInstance.conditionBackgroundMessageHandlerSet lock];
        @try {
          // Spin/wait until backgroundMessageHandlerSet
          // NB it is possible while this closure was being scheduled that
          // backgroundMessageHandlerSet is already set and this loop is skipped
          while (!sharedInstance.backgroundMessageHandlerSet) {
            DLog(@"didReceiveRemoteNotification waiting for "
                 @"sharedInstance.backgroundMessageHandlerSet %@",
                 sharedInstance.backgroundMessageHandlerSet ? @"YES" : @"NO");
            if (![sharedInstance.conditionBackgroundMessageHandlerSet
                    waitUntilDate:[NSDate dateWithTimeIntervalSinceNow:handlerWaitTimeout]]) {
              // If the client hasn't called backgroundMessageHandlerSet before the delivery's own
              // timeout, give up on this notification
              ELog(@"didReceiveRemoteNotification timed out waiting for "
                   @"sharedInstance.backgroundMessageHandlerSet");
              return;
            }
          }
          dispatch_async(dispatch_get_main_queue(), ^{
            [sharedInstance markBackgroundDeliveryEmitted:delivery];
            [[RNFBRCTEventEmitter shared] sendEventWithName:@"messaging_message_received_background"
                                                       body:body];
          });
          DLog(@"didReceiveRemoteNotification after waiting for backgroundMessageHandlerSet");
        } @finally {
          [sharedInstance.conditionBackgroundMessageHandlerSet unlock];
        }
      });
    }
  } @finally {
    [sharedInstance.conditionBackgroundMessageHandlerSet unlock];
  }
}

- (NSUInteger)pendingBackgroundDeliveryCount {
  return _pendingBackgroundDeliveries.count;
}

// Holds the completion handler until JS finishes the message, and keeps a background task open so
// async queues are not frozen meanwhile. Each delivery is finished exactly once: by JS, by its own
// timeout, or when iOS expires its background task. Main thread only.
- (RNFBMessagingBackgroundDelivery *)beginBackgroundDelivery:
                                         (void (^)(UIBackgroundFetchResult result))completionHandler
                                                 application:(UIApplication *)application {
  NSAssert([NSThread isMainThread], @"background deliveries are tracked on the main thread");
  if (_pendingBackgroundDeliveries == nil) {
    _pendingBackgroundDeliveries = [NSMutableArray array];
  }
  RNFBMessagingBackgroundDelivery *delivery = [[RNFBMessagingBackgroundDelivery alloc] init];
  delivery.completionHandler = completionHandler;
  [_pendingBackgroundDeliveries addObject:delivery];

  __weak RNFBMessagingAppDelegate *weakSelf = self;
  __weak RNFBMessagingBackgroundDelivery *weakDelivery = delivery;
  // UIKit calls this on the main thread, and the task must end before it returns.
  delivery.backgroundTaskId = [application beginBackgroundTaskWithExpirationHandler:^{
    [weakSelf finishBackgroundDelivery:weakDelivery];
  }];

  dispatch_after(
      dispatch_time(DISPATCH_TIME_NOW, (int64_t)(self.backgroundDeliveryTimeout * NSEC_PER_SEC)),
      dispatch_get_main_queue(), ^{
        [weakSelf finishBackgroundDelivery:weakDelivery];
      });
  return delivery;
}

- (void)markBackgroundDeliveryEmitted:(RNFBMessagingBackgroundDelivery *)delivery {
  NSAssert([NSThread isMainThread], @"background deliveries are tracked on the main thread");
  // A delivery its timeout already finished stays finished; JS's completion for it then matches
  // nothing.
  delivery.emitted = YES;
}

- (void)completeBackgroundDeliveryForMessageId:(nullable NSString *)messageId {
  NSAssert([NSThread isMainThread], @"background deliveries are tracked on the main thread");
  RNFBMessagingBackgroundDelivery *match = nil;
  for (RNFBMessagingBackgroundDelivery *delivery in _pendingBackgroundDeliveries) {
    if (!delivery.emitted) {
      continue;
    }
    if (messageId == nil || [delivery.messageId isEqualToString:messageId]) {
      match = delivery;
      break;
    }
  }
  [self finishBackgroundDelivery:match];
}

- (void)finishBackgroundDelivery:(RNFBMessagingBackgroundDelivery *)delivery {
  NSAssert([NSThread isMainThread], @"background deliveries are tracked on the main thread");
  if (delivery == nil || ![_pendingBackgroundDeliveries containsObject:delivery]) {
    return;
  }
  [_pendingBackgroundDeliveries removeObject:delivery];
  if (delivery.completionHandler) {
    delivery.completionHandler(UIBackgroundFetchResultNewData);
    delivery.completionHandler = nil;
  }
  if (delivery.backgroundTaskId != UIBackgroundTaskInvalid) {
    [[UIApplication sharedApplication] endBackgroundTask:delivery.backgroundTaskId];
    delivery.backgroundTaskId = UIBackgroundTaskInvalid;
  }
}

@end
