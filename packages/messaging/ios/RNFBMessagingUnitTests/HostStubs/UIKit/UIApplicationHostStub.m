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
  static UIBackgroundTaskIdentifier nextIdentifier = 1;
  UIBackgroundTaskIdentifier identifier = nextIdentifier++;
  void (^expiration)(void) = ^{
  };
  if (handler) {
    expiration = [handler copy];
  }
  self.openBackgroundTasksForTesting[@(identifier)] = expiration;
  return identifier;
}

- (void)endBackgroundTask:(UIBackgroundTaskIdentifier)identifier {
  [self.openBackgroundTasksForTesting removeObjectForKey:@(identifier)];
  [self.endedBackgroundTasksForTesting addObject:@(identifier)];
}

- (void)resetForTesting {
  self.applicationState = UIApplicationStateActive;
  self.delegate = nil;
  self.connectedScenes = [NSSet set];
  self.registeredForRemoteNotifications = NO;
  self.unregisterForRemoteNotificationsCallCountForTesting = 0;
  self.openBackgroundTasksForTesting = [NSMutableDictionary dictionary];
  self.endedBackgroundTasksForTesting = [NSMutableArray array];
}

@end
