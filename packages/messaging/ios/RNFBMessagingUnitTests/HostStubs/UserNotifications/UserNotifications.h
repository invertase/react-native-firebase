/**
 * Host-only stub for macOS XCTest. Not shipped in the production pod.
 * Constructible UNNotification for façade notificationToDict coverage.
 */
#import <Foundation/Foundation.h>

@interface UNNotificationContent : NSObject
@property(nonatomic, copy) NSDictionary *userInfo;
@end

@interface UNNotificationRequest : NSObject
@property(nonatomic, strong) UNNotificationContent *content;
@end

@interface UNNotification : NSObject
@property(nonatomic, strong) UNNotificationRequest *request;
@property(nonatomic, copy) NSDate *date;
- (instancetype)initWithUserInfo:(NSDictionary *)userInfo;
@end

@interface UNUserNotificationCenter : NSObject
+ (UNUserNotificationCenter *)currentNotificationCenter;
- (void)getDeliveredNotificationsWithCompletionHandler:
    (void (^)(NSArray<UNNotification *> *notifications))completionHandler;

#pragma mark Test knobs

@property(nonatomic, copy) NSArray<UNNotification *> *deliveredNotificationsForTesting;
- (void)resetForTesting;
@end

@protocol UNUserNotificationCenterDelegate <NSObject>
@end
