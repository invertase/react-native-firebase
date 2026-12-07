/**
 * Host-only stub for macOS XCTest. Not shipped in the production pod.
 */
#import <UIKit/UIKit.h>

@implementation UIApplication

+ (UIApplication *)sharedApplication {
  static UIApplication *shared;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    shared = [[UIApplication alloc] init];
    [shared resetForTesting];
  });
  return shared;
}

- (void)registerForRemoteNotifications {
}

- (void)unregisterForRemoteNotifications {
  self.unregisterForRemoteNotificationsCallCountForTesting += 1;
  self.registeredForRemoteNotifications = NO;
}

- (UIBackgroundTaskIdentifier)beginBackgroundTaskWithExpirationHandler:(void (^)(void))handler {
  (void)handler;
  return 1;
}

- (void)endBackgroundTask:(UIBackgroundTaskIdentifier)identifier {
  (void)identifier;
}

- (void)resetForTesting {
  self.applicationState = UIApplicationStateActive;
  self.delegate = nil;
  self.connectedScenes = [NSSet set];
  self.registeredForRemoteNotifications = NO;
  self.unregisterForRemoteNotificationsCallCountForTesting = 0;
}

@end
