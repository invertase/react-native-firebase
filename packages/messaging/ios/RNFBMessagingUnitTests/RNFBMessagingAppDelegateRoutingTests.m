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
  [delegate setValue:@0 forKey:@"_orphanedJSCompletions"];
  delegate.backgroundDeliveryTimeout = 25;
  [super tearDown];
}

#pragma mark - helpers

// Visible push with content-available, as in the GitHub report.
- (NSDictionary *)visibleContentAvailablePush {
  return @{
    @"gcm.message_id" : kMessageId,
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
  [UIApplication sharedApplication].applicationState = state;
  [[RNFBMessagingAppDelegate sharedInstance] application:[UIApplication sharedApplication]
                            didReceiveRemoteNotification:[self visibleContentAvailablePush]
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
  [self setDeliveredNotificationWithMessageId:kMessageId secondsFromForegroundEntry:-60];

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
- (NSMutableArray<NSMutableArray<NSNumber *> *> *)deliverToBackgroundPathTimes:(NSUInteger)count {
  NSMutableArray<NSMutableArray<NSNumber *> *> *results = [NSMutableArray array];
  for (NSUInteger i = 0; i < count; i++) {
    NSMutableArray<NSNumber *> *calls = [NSMutableArray array];
    [results addObject:calls];
    [self deliverToBackgroundPathInState:UIApplicationStateBackground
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

// JS finishes each emitted message once but does not say which, so the oldest goes first.
- (void)testJSCompletion_completesOldestDeliveryOnce {
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];
  UIApplication *application = [UIApplication sharedApplication];
  NSArray<NSMutableArray<NSNumber *> *> *results = [self deliverToBackgroundPathTimes:2];

  [delegate completeOldestBackgroundDelivery];

  XCTAssertEqualObjects(results, (@[ @[ @(UIBackgroundFetchResultNewData) ], @[] ]));
  XCTAssertEqual(application.endedBackgroundTasksForTesting.count, 1u);
  XCTAssertEqual(application.openBackgroundTasksForTesting.count, 1u);

  [delegate completeOldestBackgroundDelivery];

  XCTAssertEqualObjects(
      results,
      (@[ @[ @(UIBackgroundFetchResultNewData) ], @[ @(UIBackgroundFetchResultNewData) ] ]));
  XCTAssertEqual(application.openBackgroundTasksForTesting.count, 0u);
  XCTAssertEqual(delegate.pendingBackgroundDeliveryCount, 0u);
}

- (void)testJSCompletion_withNothingPending_doesNothing {
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];

  [delegate completeOldestBackgroundDelivery];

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

  [delegate completeOldestBackgroundDelivery];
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

  // JS still finishes both messages; the expired one's completion must not finish the other.
  [delegate completeOldestBackgroundDelivery];
  XCTAssertEqualObjects(results, (@[ @[], @[ @(UIBackgroundFetchResultNewData) ] ]));

  [delegate completeOldestBackgroundDelivery];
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

  [delegate completeOldestBackgroundDelivery];

  XCTAssertEqualObjects(second, (@[ @[] ]));
  XCTAssertEqual(delegate.pendingBackgroundDeliveryCount, 1u);

  [delegate completeOldestBackgroundDelivery];

  XCTAssertEqualObjects(second, (@[ @[ @(UIBackgroundFetchResultNewData) ] ]));
}

// The JS handler was registered only after the delivery timed out, so its event went out late.
- (void)testEventEmittedAfterTimeout_itsCompletionDoesNotFinishNewerDelivery {
  RNFBMessagingAppDelegate *delegate = [RNFBMessagingAppDelegate sharedInstance];
  delegate.backgroundMessageHandlerSet = NO;
  delegate.backgroundDeliveryTimeout = 0.05;
  NSArray<NSMutableArray<NSNumber *> *> *first = [self deliverToBackgroundPathTimes:1];
  [self spinMainRunLoopFor:0.2];
  XCTAssertEqualObjects(first, (@[ @[ @(UIBackgroundFetchResultNewData) ] ]));

  [delegate signalBackgroundMessageHandlerSet];
  XCTAssertEqualObjects([self sentEventNamesAfterDelivery], @[ kBackgroundEvent ]);
  delegate.backgroundDeliveryTimeout = 25;
  NSArray<NSMutableArray<NSNumber *> *> *second = [self deliverToBackgroundPathTimes:1];

  [delegate completeOldestBackgroundDelivery];

  XCTAssertEqualObjects(second, (@[ @[] ]));

  [delegate completeOldestBackgroundDelivery];

  XCTAssertEqualObjects(second, (@[ @[ @(UIBackgroundFetchResultNewData) ] ]));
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
