/**
 * Host-only stub for macOS XCTest. Not shipped in the production pod.
 */

#import "UserNotifications.h"

@implementation UNNotificationContent
@end

@implementation UNNotificationRequest
@end

@implementation UNNotification

- (instancetype)initWithUserInfo:(NSDictionary *)userInfo {
  self = [super init];
  if (self) {
    UNNotificationContent *content = [[UNNotificationContent alloc] init];
    content.userInfo = userInfo;
    UNNotificationRequest *request = [[UNNotificationRequest alloc] init];
    request.content = content;
    _request = request;
  }
  return self;
}

@end

@implementation UNUserNotificationCenter

+ (UNUserNotificationCenter *)currentNotificationCenter {
  static UNUserNotificationCenter *shared;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    shared = [[UNUserNotificationCenter alloc] init];
    [shared resetForTesting];
  });
  return shared;
}

// Like UIKit, completes on a background queue.
- (void)getDeliveredNotificationsWithCompletionHandler:
    (void (^)(NSArray<UNNotification *> *notifications))completionHandler {
  NSArray<UNNotification *> *notifications = self.deliveredNotificationsForTesting;
  dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{
    completionHandler(notifications);
  });
}

- (void)resetForTesting {
  self.deliveredNotificationsForTesting = @[];
}

@end
