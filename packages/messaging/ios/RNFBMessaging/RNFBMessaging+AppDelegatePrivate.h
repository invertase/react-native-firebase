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

#import <Foundation/Foundation.h>
#import <React/RCTBridgeModule.h>
#import <UIKit/UIKit.h>

#import "RNFBMessaging+AppDelegate.h"

NS_ASSUME_NONNULL_BEGIN

@interface RNFBMessagingAppDelegate ()

@property _Nullable RCTPromiseRejectBlock registerPromiseRejecter;
@property _Nullable RCTPromiseResolveBlock registerPromiseResolver;
@property(nonatomic, assign) NSUInteger registerPromiseGeneration;
@property(nonatomic, strong) NSCondition *conditionBackgroundMessageHandlerSet;
@property(nonatomic) BOOL backgroundMessageHandlerSet;
// How long a background delivery waits for JS before it is completed anyway.
@property(nonatomic, assign) NSTimeInterval backgroundDeliveryTimeout;
// Background deliveries whose completion handler JS has not released yet.
@property(nonatomic, readonly) NSUInteger pendingBackgroundDeliveryCount;
// When the app last launched or entered the foreground. A delivered notification dated before
// this was presented by iOS while the app was not in the foreground.
@property(atomic, strong, nullable) NSDate *foregroundEntryDate;

- (void)observe;

- (void)signalBackgroundMessageHandlerSet;

/**
 * Called on the main queue when JS finishes a background message. JS does not say which message,
 * so this completes the oldest delivery whose event was emitted, unless the call belongs to a
 * delivery that its timeout already finished. Every delivery is completed exactly once, but with
 * handlers that finish out of order the call may complete a different message than the one JS
 * finished.
 */
- (void)completeOldestBackgroundDelivery;

/**
 * Atomically replace any pending register promise. If a prior promise was pending, it is
 * rejected with `registration-superseded` (does not orphan). Returns the generation id for
 * the newly stored promise — timeouts must claim with that generation so a superseded
 * timeout cannot settle a newer call.
 */
- (NSUInteger)beginRegisterPromiseResolve:(RCTPromiseResolveBlock)resolve
                         andPromiseReject:(RCTPromiseRejectBlock)reject;

/**
 * Atomically claim and clear the pending register promise only if `generation` still matches.
 * Safe from any queue (including a background timeout queue while main is stalled).
 */
- (BOOL)claimPendingRegisterPromiseGeneration:(NSUInteger)generation
                                      resolve:(RCTPromiseResolveBlock _Nullable *_Nonnull)outResolve
                                       reject:(RCTPromiseRejectBlock _Nullable *_Nonnull)outReject;

/**
 * Atomically claim and clear whatever register promise is currently pending (success / fail
 * AppDelegate callbacks). Returns YES if a pending promise was claimed.
 */
- (BOOL)claimPendingRegisterPromiseResolve:(RCTPromiseResolveBlock _Nullable *_Nonnull)outResolve
                                    reject:(RCTPromiseRejectBlock _Nullable *_Nonnull)outReject;

@end

NS_ASSUME_NONNULL_END
