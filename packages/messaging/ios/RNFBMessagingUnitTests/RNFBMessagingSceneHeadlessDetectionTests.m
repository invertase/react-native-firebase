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

#import <RNFBApp/RNFBJSON.h>
#import <UIKit/UIKit.h>
#import <XCTest/XCTest.h>
#import <objc/runtime.h>

#import "RNFBMessaging+NSNotificationCenter.h"

static NSString *const kSceneHeadlessDetectionKey =
    @"messaging_ios_scene_headless_detection_enabled";

@interface RNFBMessagingSceneFakeRootView : UIView
@property(nonatomic, copy) NSDictionary *appProperties;
@end

@implementation RNFBMessagingSceneFakeRootView
@end

@interface RNFBMessagingSceneFakeAppDelegate : NSObject <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@end

@implementation RNFBMessagingSceneFakeAppDelegate
@end

@interface RNFBMessagingSceneHeadlessDetectionTests : XCTestCase
// UIApplication holds its delegate weakly
@property(nonatomic, strong) id<UIApplicationDelegate> appDelegate;
@end

// `usesSceneLifecycle` reads the app's Info.plist; the XCTest host has no scene manifest.
static BOOL sUsesSceneLifecycle = YES;
static IMP sOriginalUsesSceneLifecycle;

@implementation RNFBMessagingSceneHeadlessDetectionTests

+ (Method)usesSceneLifecycleMethod {
  return class_getInstanceMethod([RNFBMessagingNSNotificationCenter class],
                                 NSSelectorFromString(@"usesSceneLifecycle"));
}

+ (void)setUp {
  [super setUp];
  sOriginalUsesSceneLifecycle = method_setImplementation(
      [self usesSceneLifecycleMethod], imp_implementationWithBlock(^BOOL(id receiver) {
        return sUsesSceneLifecycle;
      }));
}

+ (void)tearDown {
  method_setImplementation([self usesSceneLifecycleMethod], sOriginalUsesSceneLifecycle);
  [super tearDown];
}

- (void)setUp {
  [super setUp];
  [self resetState];
}

- (void)tearDown {
  [self resetState];
  [super tearDown];
}

- (void)resetState {
  self.appDelegate = nil;
  [[UIApplication sharedApplication] resetForTesting];
  [RNFBJSON shared].booleanValuesForTesting = nil;
  RNFBMessagingNSNotificationCenter *center = [RNFBMessagingNSNotificationCenter sharedInstance];
  center.isHeadless = NO;
  [center setValue:@NO forKey:@"hasBeenActive"];
  sUsesSceneLifecycle = YES;
}

- (void)enableSceneHeadlessDetection {
  [RNFBJSON shared].booleanValuesForTesting = @{kSceneHeadlessDetectionKey : @YES};
}

- (void)setApplicationState:(UIApplicationState)state {
  [UIApplication sharedApplication].applicationState = state;
}

- (void)post:(NSString *)name object:(id)object {
  [[NSNotificationCenter defaultCenter] postNotificationName:name object:object];
}

- (BOOL)moduleIsHeadless {
  return [RNFBMessagingNSNotificationCenter sharedInstance].isHeadless;
}

- (RNFBMessagingSceneFakeRootView *)headlessRootView {
  RNFBMessagingSceneFakeRootView *view = [[RNFBMessagingSceneFakeRootView alloc] init];
  view.appProperties = @{@"isHeadless" : @YES};
  return view;
}

- (UIWindow *)windowWithView:(UIView *)view {
  UIViewController *controller = [[UIViewController alloc] init];
  controller.viewIfLoaded = view;
  UIWindow *window = [[UIWindow alloc] init];
  window.rootViewController = controller;
  return window;
}

- (UIWindowScene *)sceneWithView:(UIView *)view {
  UIWindowScene *scene = [[UIWindowScene alloc] init];
  scene.windows = @[ [self windowWithView:view] ];
  return scene;
}

- (BOOL)isHeadlessPropOf:(NSDictionary *)appProperties {
  return [appProperties[@"isHeadless"] boolValue];
}

#pragma mark - initial props

- (BOOL)initialPropsHeadlessWithLaunchOptions:(NSDictionary *)launchOptions {
  return [[RNFBMessagingNSNotificationCenter sharedInstance]
      isHeadlessForInitialPropsWithLaunchOptions:launchOptions];
}

- (void)testRemoteNotificationLaunchOption_inBackground_isHeadlessWithFlagOffOrOn {
  NSDictionary *launchOptions = @{UIApplicationLaunchOptionsRemoteNotificationKey : @{}};
  [self setApplicationState:UIApplicationStateBackground];

  XCTAssertTrue([self initialPropsHeadlessWithLaunchOptions:launchOptions]);
  [self enableSceneHeadlessDetection];
  XCTAssertTrue([self initialPropsHeadlessWithLaunchOptions:launchOptions]);
  XCTAssertFalse([self moduleIsHeadless]);
}

- (void)testRemoteNotificationLaunchOption_inactive_isNotHeadlessWithFlagOn {
  [self enableSceneHeadlessDetection];
  [self setApplicationState:UIApplicationStateInactive];

  XCTAssertFalse([self initialPropsHeadlessWithLaunchOptions:@{
    UIApplicationLaunchOptionsRemoteNotificationKey : @{}
  }]);
  XCTAssertFalse([self moduleIsHeadless]);
}

- (void)testFlagOff_backgroundWithoutLaunchOptions_isNotHeadless {
  [self setApplicationState:UIApplicationStateBackground];

  XCTAssertFalse([self initialPropsHeadlessWithLaunchOptions:nil]);
  XCTAssertFalse([self moduleIsHeadless]);
}

- (void)testFlagExplicitlyOff_backgroundWithoutLaunchOptions_isNotHeadless {
  [RNFBJSON shared].booleanValuesForTesting = @{kSceneHeadlessDetectionKey : @NO};
  [self setApplicationState:UIApplicationStateBackground];

  XCTAssertFalse([self initialPropsHeadlessWithLaunchOptions:@{}]);
  XCTAssertFalse([self moduleIsHeadless]);
}

- (void)testFlagOn_backgroundWithoutLaunchOptions_isHeadless {
  [self enableSceneHeadlessDetection];
  [self setApplicationState:UIApplicationStateBackground];

  XCTAssertTrue([self initialPropsHeadlessWithLaunchOptions:nil]);
  XCTAssertTrue([self moduleIsHeadless]);
}

- (void)testFlagOn_inactiveWithoutLaunchOptions_isNotHeadless {
  [self enableSceneHeadlessDetection];
  [self setApplicationState:UIApplicationStateInactive];

  XCTAssertFalse([self initialPropsHeadlessWithLaunchOptions:nil]);
  XCTAssertFalse([self moduleIsHeadless]);
}

- (void)testFlagOn_sceneConnectsInBackgroundAfterActive_isNotHeadless {
  [self enableSceneHeadlessDetection];
  [self post:UIApplicationDidBecomeActiveNotification object:nil];
  [self setApplicationState:UIApplicationStateBackground];

  XCTAssertFalse([self initialPropsHeadlessWithLaunchOptions:nil]);
  XCTAssertFalse([self moduleIsHeadless]);
}

- (void)testFlagOnWithoutSceneManifest_backgroundWithoutLaunchOptions_isNotHeadless {
  [self enableSceneHeadlessDetection];
  sUsesSceneLifecycle = NO;
  [self setApplicationState:UIApplicationStateBackground];

  XCTAssertFalse([self initialPropsHeadlessWithLaunchOptions:nil]);
  XCTAssertFalse([self moduleIsHeadless]);
}

- (void)testFlagOn_didFinishLaunchingBeforeSceneConnects_keepsSceneDetection {
  [self enableSceneHeadlessDetection];
  [self setApplicationState:UIApplicationStateBackground];

  [self post:UIApplicationDidFinishLaunchingNotification object:[UIApplication sharedApplication]];
  XCTAssertFalse([self moduleIsHeadless]);

  XCTAssertTrue([self initialPropsHeadlessWithLaunchOptions:nil]);
  XCTAssertTrue([self moduleIsHeadless]);
}

#pragma mark - remote notification before the app was active

- (void)testFlagOff_remoteNotificationInBackground_leavesModuleFlag {
  [self setApplicationState:UIApplicationStateBackground];

  [self post:@"RNFBMessagingDidReceiveRemoteNotification" object:@{}];

  XCTAssertFalse([self moduleIsHeadless]);
}

- (void)testFlagOn_remoteNotificationInBackgroundBeforeActive_isHeadless {
  [self enableSceneHeadlessDetection];
  [self setApplicationState:UIApplicationStateBackground];

  [self post:@"RNFBMessagingDidReceiveRemoteNotification" object:@{}];

  XCTAssertTrue([self moduleIsHeadless]);
}

- (void)testFlagOn_remoteNotificationInBackgroundAfterActive_isNotHeadless {
  [self enableSceneHeadlessDetection];
  [self post:UIApplicationDidBecomeActiveNotification object:nil];
  [self setApplicationState:UIApplicationStateBackground];

  [self post:@"RNFBMessagingDidReceiveRemoteNotification" object:@{}];

  XCTAssertFalse([self moduleIsHeadless]);
}

- (void)testFlagOn_remoteNotificationWhileActive_isNotHeadless {
  [self enableSceneHeadlessDetection];

  [self post:@"RNFBMessagingDidReceiveRemoteNotification" object:@{}];

  XCTAssertFalse([self moduleIsHeadless]);
}

#pragma mark - reset per scene

- (void)testFlagOn_sceneWillEnterForeground_resetsOnlyThatScene {
  [self enableSceneHeadlessDetection];
  RNFBMessagingSceneFakeRootView *foregroundView = [self headlessRootView];
  RNFBMessagingSceneFakeRootView *backgroundView = [self headlessRootView];
  UIWindowScene *foregroundScene = [self sceneWithView:foregroundView];
  [UIApplication sharedApplication].connectedScenes =
      [NSSet setWithObjects:foregroundScene, [self sceneWithView:backgroundView], nil];
  [RNFBMessagingNSNotificationCenter sharedInstance].isHeadless = YES;

  [self post:UISceneWillEnterForegroundNotification object:foregroundScene];

  XCTAssertFalse([self isHeadlessPropOf:foregroundView.appProperties]);
  XCTAssertTrue([self isHeadlessPropOf:backgroundView.appProperties]);
  XCTAssertFalse([self moduleIsHeadless]);
}

- (void)testFlagOff_sceneWillEnterForeground_doesNothing {
  RNFBMessagingSceneFakeRootView *view = [self headlessRootView];
  UIWindowScene *scene = [self sceneWithView:view];
  [UIApplication sharedApplication].connectedScenes = [NSSet setWithObject:scene];
  [RNFBMessagingNSNotificationCenter sharedInstance].isHeadless = YES;

  [self post:UISceneWillEnterForegroundNotification object:scene];

  XCTAssertTrue([self isHeadlessPropOf:view.appProperties]);
  XCTAssertTrue([self moduleIsHeadless]);
}

- (void)testFlagOn_sceneWillEnterForegroundForNonWindowScene_isIgnored {
  [self enableSceneHeadlessDetection];
  [RNFBMessagingNSNotificationCenter sharedInstance].isHeadless = YES;

  [self post:UISceneWillEnterForegroundNotification object:[[UIScene alloc] init]];

  XCTAssertTrue([self moduleIsHeadless]);
}

- (void)testFlagOn_appWillEnterForegroundWithScenes_leavesSceneRootViews {
  [self enableSceneHeadlessDetection];
  RNFBMessagingSceneFakeRootView *view = [self headlessRootView];
  [UIApplication sharedApplication].connectedScenes =
      [NSSet setWithObject:[self sceneWithView:view]];
  [RNFBMessagingNSNotificationCenter sharedInstance].isHeadless = YES;

  [self post:UIApplicationWillEnterForegroundNotification object:nil];

  XCTAssertTrue([self isHeadlessPropOf:view.appProperties]);
  XCTAssertFalse([self moduleIsHeadless]);
}

- (void)testFlagOn_appWillEnterForegroundWithoutScenes_resetsDelegateWindow {
  [self enableSceneHeadlessDetection];
  RNFBMessagingSceneFakeRootView *view = [self headlessRootView];
  RNFBMessagingSceneFakeAppDelegate *delegate = [[RNFBMessagingSceneFakeAppDelegate alloc] init];
  delegate.window = [self windowWithView:view];
  self.appDelegate = delegate;
  [UIApplication sharedApplication].delegate = delegate;
  [UIApplication sharedApplication].connectedScenes = [NSSet setWithObject:[[UIScene alloc] init]];
  [RNFBMessagingNSNotificationCenter sharedInstance].isHeadless = YES;

  [self post:UIApplicationWillEnterForegroundNotification object:nil];

  XCTAssertFalse([self isHeadlessPropOf:view.appProperties]);
  XCTAssertFalse([self moduleIsHeadless]);
}

- (void)testFlagOff_appWillEnterForeground_resetsSceneRootViews {
  RNFBMessagingSceneFakeRootView *view = [self headlessRootView];
  [UIApplication sharedApplication].connectedScenes =
      [NSSet setWithObject:[self sceneWithView:view]];
  [RNFBMessagingNSNotificationCenter sharedInstance].isHeadless = YES;

  [self post:UIApplicationWillEnterForegroundNotification object:nil];

  XCTAssertFalse([self isHeadlessPropOf:view.appProperties]);
  XCTAssertFalse([self moduleIsHeadless]);
}

- (void)testFlagOn_sceneWillEnterForeground_leavesDelegateWindowOutsideScene {
  [self enableSceneHeadlessDetection];
  RNFBMessagingSceneFakeRootView *sceneView = [self headlessRootView];
  RNFBMessagingSceneFakeRootView *delegateView = [self headlessRootView];
  RNFBMessagingSceneFakeAppDelegate *delegate = [[RNFBMessagingSceneFakeAppDelegate alloc] init];
  delegate.window = [self windowWithView:delegateView];
  self.appDelegate = delegate;
  [UIApplication sharedApplication].delegate = delegate;
  UIWindowScene *scene = [self sceneWithView:sceneView];
  [UIApplication sharedApplication].connectedScenes = [NSSet setWithObject:scene];

  [self post:UISceneWillEnterForegroundNotification object:scene];

  XCTAssertFalse([self isHeadlessPropOf:sceneView.appProperties]);
  XCTAssertTrue([self isHeadlessPropOf:delegateView.appProperties]);
}

- (void)testFlagOnWithoutSceneManifest_appWillEnterForeground_resetsSceneRootViews {
  [self enableSceneHeadlessDetection];
  sUsesSceneLifecycle = NO;
  RNFBMessagingSceneFakeRootView *view = [self headlessRootView];
  [UIApplication sharedApplication].connectedScenes =
      [NSSet setWithObject:[self sceneWithView:view]];
  [RNFBMessagingNSNotificationCenter sharedInstance].isHeadless = YES;

  [self post:UIApplicationWillEnterForegroundNotification object:nil];

  XCTAssertFalse([self isHeadlessPropOf:view.appProperties]);
  XCTAssertFalse([self moduleIsHeadless]);
}

- (void)testFlagOnWithoutSceneManifest_sceneWillEnterForeground_doesNothing {
  [self enableSceneHeadlessDetection];
  sUsesSceneLifecycle = NO;
  RNFBMessagingSceneFakeRootView *view = [self headlessRootView];
  UIWindowScene *scene = [self sceneWithView:view];
  [UIApplication sharedApplication].connectedScenes = [NSSet setWithObject:scene];
  [RNFBMessagingNSNotificationCenter sharedInstance].isHeadless = YES;

  [self post:UISceneWillEnterForegroundNotification object:scene];

  XCTAssertTrue([self isHeadlessPropOf:view.appProperties]);
  XCTAssertTrue([self moduleIsHeadless]);
}

- (void)testFlagOnWithoutSceneManifest_remoteNotificationInBackground_leavesModuleFlag {
  [self enableSceneHeadlessDetection];
  sUsesSceneLifecycle = NO;
  [self setApplicationState:UIApplicationStateBackground];

  [self post:@"RNFBMessagingDidReceiveRemoteNotification" object:@{}];

  XCTAssertFalse([self moduleIsHeadless]);
}

@end
