/**
 * Copyright (c) 2016-present Invertase Limited & Contributors
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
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

#import <RNFBApp/RNFBRCTEventEmitter.h>
#import <UIKit/UIKit.h>
#import <UserNotifications/UserNotifications.h>
#import <XCTest/XCTest.h>
#import <objc/runtime.h>

#import "RNFBMessaging+AppDelegatePrivate.h"

static NSString *const kForegroundEvent = @"messaging_message_received";
static NSString *const kBackgroundEvent = @"messaging_message_received_background";
static NSString *const kMessageId = @"0:1733580000000000%abc";

@interface RNFBMessagingAppDelegate (RoutingTests)
- (void)finishBackgroundDelivery:(id)delivery;
@end

@interface RNFBMessagingAppDelegateRoutingTests : XCTestCase
@property(nonatomic, strong) NSDate *foregroundEntryDate;
@property(nonatomic, assign) NSUInteger deliveryCount;
@end

@implementation RNFBMessagingAppDelegateRoutingTests

- (void)setUp {
  [super setUp];
  [[UIApplication sharedApplication] resetForTesting];
  [[UNUserNotificationCenter currentNotificationCenter] resetForTesting];
  [[RNFBRCTEventEmitter shared] resetForTesting];
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];
  [delegate signalBackgroundMessageHandlerSet];
  self.foregroundEntryDate = [NSDate date];
  delegate.foregroundEntryDate = self.foregroundEntryDate;
  self.deliveryCount = 0;
}

- (void)tearDown {
  [[UIApplication sharedApplication] resetForTesting];
  [[UNUserNotificationCenter currentNotificationCenter] resetForTesting];
  [[RNFBRCTEventEmitter shared] resetForTesting];
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];
  delegate.foregroundEntryDate = nil;
  for (id delivery in [[delegate valueForKey:@"_pendingBackgroundDeliveries"] copy]) {
    [delegate finishBackgroundDelivery:delivery];
  }
  delegate.backgroundDeliveryTimeout = 25;
  [super tearDown];
}

#pragma mark - helpers

// Visible push with content-available, as in the GitHub report.
- (NSDictionary *)visibleContentAvailablePush {
  return [self visibleContentAvailablePushWithMessageId:kMessageId];
}

- (NSDictionary *)visibleContentAvailablePushWithMessageId:(NSString *)messageId {
  return @{
    @"gcm.message_id" : messageId,
    @"aps" : @{
      @"alert" : @{@"title" : @"Hello", @"body" : @"Test"},
      @"content-available" : @1,
      @"mutable-content" : @1,
    },
  };
}

- (void)setDeliveredNotificationWithMessageId:(NSString *)messageId
                   secondsFromForegroundEntry:(NSTimeInterval)offset {
  UNNotification *notification =
      [[UNNotification alloc] initWithUserInfo:@{@"gcm.message_id" : messageId}];
  notification.date = [self.foregroundEntryDate dateByAddingTimeInterval:offset];
  [UNUserNotificationCenter currentNotificationCenter].deliveredNotificationsForTesting =
      @[ notification ];
}

- (void)deliver:(NSDictionary *)userInfo
            inState:(UIApplicationState)state
                 to:(id)receiver
    expectingResult:(UIBackgroundFetchResult)expected {
  XCTestExpectation *completed = [self expectationWithDescription:@"completion handler"];
  completed.expectedFulfillmentCount = 1;
  completed.assertForOverFulfill = YES;
  [UIApplication sharedApplication].applicationState = state;
  [(RNFBMessagingAppDelegate *)receiver application:[UIApplication sharedApplication]
                       didReceiveRemoteNotification:userInfo
                             fetchCompletionHandler:^(UIBackgroundFetchResult result) {
                               XCTAssertEqual(result, expected);
                               [completed fulfill];
                             }];
  [self waitForExpectations:@[ completed ] timeout:2];
}

// For paths that complete straight away (onMessage).
- (void)deliverInState:(UIApplicationState)state {
  [self deliver:[self visibleContentAvailablePush]
              inState:state
                   to:[RNFBMessagingAppDelegate sharedInstance]
      expectingResult:UIBackgroundFetchResultNoData];
}

// The background path hands the completion handler to JS, so it is not called here.
- (void)deliverToBackgroundPathInState:(UIApplicationState)state {
  [self deliverToBackgroundPathInState:state
                     completionHandler:^(UIBackgroundFetchResult result) {
                       (void)result;
                     }];
}

- (void)deliverToBackgroundPathInState:(UIApplicationState)state
                     completionHandler:(void (^)(UIBackgroundFetchResult result))completionHandler {
  [self deliverToBackgroundPathInState:state
                             messageId:kMessageId
                     completionHandler:completionHandler];
}

- (void)deliverToBackgroundPathInState:(UIApplicationState)state
                             messageId:(NSString *)messageId
                     completionHandler:(void (^)(UIBackgroundFetchResult result))completionHandler {
  [UIApplication sharedApplication].applicationState = state;
  [[RNFBMessagingAppDelegate sharedInstance]
                       application:[UIApplication sharedApplication]
      didReceiveRemoteNotification:[self visibleContentAvailablePushWithMessageId:messageId]
            fetchCompletionHandler:completionHandler];
}

- (void)assertCompletionHandlerHeldForJS {
  XCTAssertEqual([RNFBMessagingAppDelegate sharedInstance].pendingBackgroundDeliveryCount, 1u);
}

- (void)spinMainRunLoopFor:(NSTimeInterval)seconds {
  [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]];
}

// Spins the main run loop briefly, so the suite stays well under the background path's 25 s timer.
- (NSArray<NSString *> *)sentEventNamesAfterDelivery {
  RNFBRCTEventEmitter *emitter = [RNFBRCTEventEmitter shared];
  NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:2];
  while (emitter.sentEventsForTesting.count == 0 && [deadline timeIntervalSinceNow] > 0) {
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
  }
  return [emitter.sentEventsForTesting valueForKey:@"name"];
}

#pragma mark - routing

- (void)testBackground_routesToBackgroundHandler {
  [self deliverToBackgroundPathInState:UIApplicationStateBackground];

  XCTAssertEqualObjects([self sentEventNamesAfterDelivery], @[ kBackgroundEvent ]);
  [self assertCompletionHandlerHeldForJS];
}

- (void)testActive_routesToOnMessage {
  [self deliverInState:UIApplicationStateActive];

  XCTAssertEqualObjects([self sentEventNamesAfterDelivery], @[ kForegroundEvent ]);
}

// The held-back delivery can also land after the app became active.
- (void)testActive_presentedBeforeForegroundEntry_routesToBackgroundHandler {
  [self setDeliveredNotificationWithMessageId:kMessageId secondsFromForegroundEntry:-60];

  [self deliverToBackgroundPathInState:UIApplicationStateActive];

  XCTAssertEqualObjects([self sentEventNamesAfterDelivery], @[ kBackgroundEvent ]);
  [self assertCompletionHandlerHeldForJS];
}

// A push presented while the app was already in the foreground is a genuine foreground message.
- (void)testActive_presentedAfterForegroundEntry_routesToOnMessage {
  [self setDeliveredNotificationWithMessageId:kMessageId secondsFromForegroundEntry:5];

  [self deliverInState:UIApplicationStateActive];

  XCTAssertEqualObjects([self sentEventNamesAfterDelivery], @[ kForegroundEvent ]);
}

// iOS presented the push while the app was suspended or terminated, held back its
// content-available delivery, and handed it over as the app came to the foreground.
- (void)testInactive_presentedBeforeForegroundEntry_routesToBackgroundHandler {
  [self setDeliveredNotificationWithMessageId:kMessageId secondsFromForegroundEntry:-60];

  [self deliverToBackgroundPathInState:UIApplicationStateInactive];

  XCTAssertEqualObjects([self sentEventNamesAfterDelivery], @[ kBackgroundEvent ]);
  [self assertCompletionHandlerHeldForJS];
}

// A new push presented while the app is in the foreground but Inactive (Control Center open,
// incoming call) is a genuine foreground message.
- (void)testInactive_presentedAfterForegroundEntry_routesToOnMessage {
  [self setDeliveredNotificationWithMessageId:kMessageId secondsFromForegroundEntry:5];

  [self deliverInState:UIApplicationStateInactive];

  XCTAssertEqualObjects([self sentEventNamesAfterDelivery], @[ kForegroundEvent ]);
}

- (void)testInactive_otherMessagePresented_routesToOnMessage {
  [self setDeliveredNotificationWithMessageId:@"0:other" secondsFromForegroundEntry:-60];

  [self deliverInState:UIApplicationStateInactive];

  XCTAssertEqualObjects([self sentEventNamesAfterDelivery], @[ kForegroundEvent ]);
}

// Tapped or cleared notifications leave the delivered list, so they cannot be matched.
- (void)testInactive_nothingDelivered_routesToOnMessage {
  [self deliverInState:UIApplicationStateInactive];

  XCTAssertEqualObjects([self sentEventNamesAfterDelivery], @[ kForegroundEvent ]);
}

- (void)testInactive_noForegroundEntryRecorded_routesToOnMessage {
  [self setDeliveredNotificationWithMessageId:kMessageId secondsFromForegroundEntry:-60];
  [RNFBMessagingAppDelegate sharedInstance].foregroundEntryDate = nil;

  [self deliverInState:UIApplicationStateInactive];

  XCTAssertEqualObjects([self sentEventNamesAfterDelivery], @[ kForegroundEvent ]);
}

- (void)testInactive_dataOnlyMessage_routesToOnMessage {
  [self setDeliveredNotificationWithMessageId:kMessageId secondsFromForegroundEntry:-60];
  NSDictionary *dataOnly = @{@"gcm.message_id" : kMessageId, @"aps" : @{@"content-available" : @1}};

  [self deliver:dataOnly
              inState:UIApplicationStateInactive
                   to:[RNFBMessagingAppDelegate sharedInstance]
      expectingResult:UIBackgroundFetchResultNoData];

  XCTAssertEqualObjects([self sentEventNamesAfterDelivery], @[ kForegroundEvent ]);
}

- (void)testNonFCMMessage_completesWithoutEvent {
  [self deliver:@{@"aps" : @{@"alert" : @"Hello"}}
              inState:UIApplicationStateInactive
                   to:[RNFBMessagingAppDelegate sharedInstance]
      expectingResult:UIBackgroundFetchResultNoData];

  XCTAssertEqual([RNFBRCTEventEmitter shared].sentEventsForTesting.count, 0u);
}

// `observe` adds this method to the host app delegate's class when it has no implementation,
// so `self` is then not an RNFBMessagingAppDelegate.
- (void)testDonorMethodOnHostAppDelegate_routesLikeSharedInstance {
  SEL selector = @selector(application:didReceiveRemoteNotification:fetchCompletionHandler:);
  NSString *className =
      [@"RNFBMessagingRoutingTestsHost_" stringByAppendingString:[NSUUID UUID].UUIDString];
  Class hostClass = objc_allocateClassPair(
      [NSObject class],
      [[className stringByReplacingOccurrencesOfString:@"-" withString:@""] UTF8String], 0);
  XCTAssertNotNil(hostClass);
  Method donor = class_getInstanceMethod([RNFBMessagingAppDelegate class], selector);
  class_addMethod(hostClass, selector, method_getImplementation(donor),
                  method_getTypeEncoding(donor));
  objc_registerClassPair(hostClass);
  [self setDeliveredNotificationWithMessageId:kMessageId secondsFromForegroundEntry:5];

  [self deliver:[self visibleContentAvailablePush]
              inState:UIApplicationStateInactive
                   to:[[hostClass alloc] init]
      expectingResult:UIBackgroundFetchResultNoData];

  XCTAssertEqualObjects([self sentEventNamesAfterDelivery], @[ kForegroundEvent ]);
}

#pragma mark - background deliveries

// Records each delivery's completion results, in the order deliveries were made.
// Each delivery's message ID is messageIdForDelivery:index, counted across the test.
- (NSString *)messageIdForDelivery:(NSUInteger)index {
  return [NSString stringWithFormat:@"0:%lu", (unsigned long)index];
}

- (NSMutableArray<NSMutableArray<NSNumber *> *> *)deliverToBackgroundPathTimes:(NSUInteger)count {
  NSMutableArray<NSMutableArray<NSNumber *> *> *results = [NSMutableArray array];
  for (NSUInteger i = 0; i < count; i++) {
    NSMutableArray<NSNumber *> *calls = [NSMutableArray array];
    [results addObject:calls];
    [self deliverToBackgroundPathInState:UIApplicationStateBackground
                               messageId:[self messageIdForDelivery:self.deliveryCount++]
                       completionHandler:^(UIBackgroundFetchResult result) {
                         [calls addObject:@(result)];
                       }];
  }
  // Let the events reach JS.
  [self spinMainRunLoopFor:0.02];
  return results;
}

- (void)testOverlappingDeliveries_eachKeepsItsOwnHandlerAndTask {
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];
  UIApplication *application = [UIApplication sharedApplication];

  NSArray<NSMutableArray<NSNumber *> *> *results = [self deliverToBackgroundPathTimes:2];

  XCTAssertEqual(delegate.pendingBackgroundDeliveryCount, 2u);
  XCTAssertEqual(application.openBackgroundTasksForTesting.count, 2u);
  XCTAssertEqualObjects(results, (@[ @[], @[] ]));
}

- (void)completeMessage:(NSUInteger)index {
  [[RNFBMessagingAppDelegate sharedInstance]
      completeBackgroundDeliveryForMessageId:[self messageIdForDelivery:index]];
}

// JS passes back the messageId it handled, so handlers may finish in any order.
- (void)testJSCompletion_completesThatDeliveryOnce {
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];
  UIApplication *application = [UIApplication sharedApplication];
  NSArray<NSMutableArray<NSNumber *> *> *results = [self deliverToBackgroundPathTimes:2];

  [self completeMessage:1];

  XCTAssertEqualObjects(results, (@[ @[], @[ @(UIBackgroundFetchResultNewData) ] ]));
  XCTAssertEqual(application.endedBackgroundTasksForTesting.count, 1u);
  XCTAssertEqual(application.openBackgroundTasksForTesting.count, 1u);

  [self completeMessage:1];
  XCTAssertEqualObjects(results, (@[ @[], @[ @(UIBackgroundFetchResultNewData) ] ]));

  [self completeMessage:0];

  XCTAssertEqualObjects(
      results,
      (@[ @[ @(UIBackgroundFetchResultNewData) ], @[ @(UIBackgroundFetchResultNewData) ] ]));
  XCTAssertEqual(application.openBackgroundTasksForTesting.count, 0u);
  XCTAssertEqual(delegate.pendingBackgroundDeliveryCount, 0u);
}

// Without a messageId the oldest emitted delivery goes first.
- (void)testJSCompletionWithoutMessageId_completesOldestDelivery {
  NSArray<NSMutableArray<NSNumber *> *> *results = [self deliverToBackgroundPathTimes:2];

  [[RNFBMessagingAppDelegate sharedInstance] completeBackgroundDeliveryForMessageId:nil];

  XCTAssertEqualObjects(results, (@[ @[ @(UIBackgroundFetchResultNewData) ], @[] ]));
}

- (void)testJSCompletion_withNothingPending_doesNothing {
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];

  [self completeMessage:0];
  [delegate completeBackgroundDeliveryForMessageId:nil];

  XCTAssertEqual(delegate.pendingBackgroundDeliveryCount, 0u);
  XCTAssertEqual([UIApplication sharedApplication].endedBackgroundTasksForTesting.count, 0u);
}

- (void)testTimeout_completesOnlyItsOwnDelivery {
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];
  delegate.backgroundDeliveryTimeout = 0.05;
  NSArray<NSMutableArray<NSNumber *> *> *first = [self deliverToBackgroundPathTimes:1];
  delegate.backgroundDeliveryTimeout = 25;
  NSArray<NSMutableArray<NSNumber *> *> *second = [self deliverToBackgroundPathTimes:1];

  [self spinMainRunLoopFor:0.2];

  XCTAssertEqualObjects(first, (@[ @[ @(UIBackgroundFetchResultNewData) ] ]));
  XCTAssertEqualObjects(second, (@[ @[] ]));
  XCTAssertEqual(delegate.pendingBackgroundDeliveryCount, 1u);
  XCTAssertEqual([UIApplication sharedApplication].openBackgroundTasksForTesting.count, 1u);
}

- (void)testTimeoutAfterJSCompletion_doesNotCompleteAgain {
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];
  delegate.backgroundDeliveryTimeout = 0.05;
  NSArray<NSMutableArray<NSNumber *> *> *results = [self deliverToBackgroundPathTimes:1];

  [self completeMessage:0];
  [self spinMainRunLoopFor:0.2];

  XCTAssertEqualObjects(results, (@[ @[ @(UIBackgroundFetchResultNewData) ] ]));
  XCTAssertEqual([UIApplication sharedApplication].endedBackgroundTasksForTesting.count, 1u);
}

- (void)testTaskExpiration_finishesThatDeliveryOnly {
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];
  UIApplication *application = [UIApplication sharedApplication];
  NSArray<NSMutableArray<NSNumber *> *> *results = [self deliverToBackgroundPathTimes:2];
  NSNumber *secondTask = [[application.openBackgroundTasksForTesting.allKeys
      sortedArrayUsingSelector:@selector(compare:)] lastObject];

  application.openBackgroundTasksForTesting[secondTask]();

  XCTAssertEqualObjects(results, (@[ @[], @[ @(UIBackgroundFetchResultNewData) ] ]));
  XCTAssertEqualObjects(application.endedBackgroundTasksForTesting, @[ secondTask ]);

  // JS still finishes the expired message; that must not finish the other one.
  [self completeMessage:1];
  XCTAssertEqualObjects(results, (@[ @[], @[ @(UIBackgroundFetchResultNewData) ] ]));

  [self completeMessage:0];
  XCTAssertEqualObjects(
      results,
      (@[ @[ @(UIBackgroundFetchResultNewData) ], @[ @(UIBackgroundFetchResultNewData) ] ]));
  XCTAssertEqual(delegate.pendingBackgroundDeliveryCount, 0u);
}

// JS ran past the timeout; its late completion belongs to the finished delivery.
- (void)testLateJSCompletionAfterTimeout_doesNotFinishNewerDelivery {
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];
  delegate.backgroundDeliveryTimeout = 0.05;
  NSArray<NSMutableArray<NSNumber *> *> *first = [self deliverToBackgroundPathTimes:1];
  [self spinMainRunLoopFor:0.2];
  XCTAssertEqualObjects(first, (@[ @[ @(UIBackgroundFetchResultNewData) ] ]));
  delegate.backgroundDeliveryTimeout = 25;
  NSArray<NSMutableArray<NSNumber *> *> *second = [self deliverToBackgroundPathTimes:1];

  [self completeMessage:0];

  XCTAssertEqualObjects(second, (@[ @[] ]));
  XCTAssertEqual(delegate.pendingBackgroundDeliveryCount, 1u);

  [self completeMessage:1];

  XCTAssertEqualObjects(second, (@[ @[ @(UIBackgroundFetchResultNewData) ] ]));
}

// A timed-out delivery whose JS completion never comes (JS reloaded, or a handler that never
// settles) must not hold back later deliveries.
- (void)testLostJSCompletionAfterTimeout_laterDeliveriesCompleteWhenJSFinishes {
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];
  delegate.backgroundDeliveryTimeout = 0.05;
  [self deliverToBackgroundPathTimes:1];
  [self spinMainRunLoopFor:0.2];
  delegate.backgroundDeliveryTimeout = 25;

  for (NSUInteger index = 1; index <= 2; index++) {
    NSArray<NSMutableArray<NSNumber *> *> *results = [self deliverToBackgroundPathTimes:1];

    [self completeMessage:index];

    XCTAssertEqualObjects(results, (@[ @[ @(UIBackgroundFetchResultNewData) ] ]));
    XCTAssertEqual(delegate.pendingBackgroundDeliveryCount, 0u);
  }
}

// The JS handler was registered only after the delivery timed out: the message is dropped, and
// later deliveries are unaffected.
- (void)testHandlerSetAfterTimeout_dropsThatMessageOnly {
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];
  delegate.backgroundMessageHandlerSet = NO;
  delegate.backgroundDeliveryTimeout = 0.05;
  NSArray<NSMutableArray<NSNumber *> *> *first = [self deliverToBackgroundPathTimes:1];
  [self spinMainRunLoopFor:0.2];
  XCTAssertEqualObjects(first, (@[ @[ @(UIBackgroundFetchResultNewData) ] ]));

  [delegate signalBackgroundMessageHandlerSet];
  [self spinMainRunLoopFor:0.05];
  XCTAssertEqual([RNFBRCTEventEmitter shared].sentEventsForTesting.count, 0u);
  delegate.backgroundDeliveryTimeout = 25;
  NSArray<NSMutableArray<NSNumber *> *> *second = [self deliverToBackgroundPathTimes:1];

  [self completeMessage:0];

  XCTAssertEqualObjects(second, (@[ @[] ]));

  [self completeMessage:1];

  XCTAssertEqualObjects(second, (@[ @[ @(UIBackgroundFetchResultNewData) ] ]));
}

// A held-back message that arrives before JS registers the background handler waits for it.
- (void)testInactive_presentedBeforeForegroundEntry_waitsForBackgroundHandler {
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];
  delegate.backgroundMessageHandlerSet = NO;
  [self setDeliveredNotificationWithMessageId:kMessageId secondsFromForegroundEntry:-60];

  [self deliverToBackgroundPathInState:UIApplicationStateInactive];
  [self spinMainRunLoopFor:0.1];

  XCTAssertEqual([RNFBRCTEventEmitter shared].sentEventsForTesting.count, 0u);
  [self assertCompletionHandlerHeldForJS];

  [delegate signalBackgroundMessageHandlerSet];

  XCTAssertEqualObjects([self sentEventNamesAfterDelivery], @[ kBackgroundEvent ]);
}

#pragma mark - foreground entry

- (void)assertNotificationRecordsForegroundEntry:(NSString *)name object:(id)object {
  [RNFBMessagingAppDelegate sharedInstance].foregroundEntryDate = nil;
  NSDate *before = [NSDate date];

  [[NSNotificationCenter defaultCenter] postNotificationName:name object:object];

  NSDate *recorded = [RNFBMessagingAppDelegate sharedInstance].foregroundEntryDate;
  XCTAssertNotNil(recorded, @"%@", name);
  XCTAssertNotEqual([recorded compare:before], NSOrderedAscending, @"%@", name);
}

- (void)testLaunch_recordsForegroundEntry {
  [self assertNotificationRecordsForegroundEntry:UIApplicationDidFinishLaunchingNotification
                                          object:nil];
}

- (void)testApplicationWillEnterForeground_recordsForegroundEntry {
  [self assertNotificationRecordsForegroundEntry:UIApplicationWillEnterForegroundNotification
                                          object:nil];
}

- (void)testSceneWillEnterForeground_recordsForegroundEntry {
  [self assertNotificationRecordsForegroundEntry:UISceneWillEnterForegroundNotification
                                          object:[[UIWindowScene alloc] init]];
}

@end
