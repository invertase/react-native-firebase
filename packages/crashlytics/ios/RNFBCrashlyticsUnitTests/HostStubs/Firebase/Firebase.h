/**
 * Host-only stub for macOS XCTest. Not shipped in the production pod.
 * Enough of Firebase Crashlytics for compiling RNFBCrashlyticsHelper.m
 * and asserting SDK call wiring without linking the real SDK.
 */
#import <Foundation/Foundation.h>

@interface FIRStackFrame : NSObject
@property(nonatomic, readonly, copy) NSString *symbol;
@property(nonatomic, readonly, copy) NSString *file;
@property(nonatomic, readonly, assign) uint32_t line;
+ (instancetype)stackFrameWithSymbol:(NSString *)symbol file:(NSString *)file line:(uint32_t)line;
@end

@interface FIRExceptionModel : NSObject
@property(nonatomic, readonly, copy) NSString *name;
@property(nonatomic, readonly, copy) NSString *reason;
@property(nonatomic, copy, nullable) NSArray<FIRStackFrame *> *stackTrace;
+ (instancetype)exceptionModelWithName:(NSString *)name reason:(NSString *)reason;
@end

@interface FIRCrashlytics : NSObject

+ (instancetype)crashlytics;

- (void)checkForUnsentReportsWithCompletion:(void (^)(BOOL unsentReports))completion;
- (void)deleteUnsentReports;
- (void)setCrashlyticsCollectionEnabled:(BOOL)enabled;
- (BOOL)didCrashDuringPreviousExecution;
- (void)log:(NSString *)message;
- (void)sendUnsentReports;
- (void)setCustomValue:(nullable id)value forKey:(NSString *)key;
- (void)setUserID:(NSString *)userID;
- (void)recordExceptionModel:(FIRExceptionModel *)exceptionModel;

/** Test seams */
@property(class, nonatomic, assign) BOOL didCrashDuringPreviousExecutionValue;
@property(class, nonatomic, assign) BOOL checkForUnsentReportsValue;
@property(class, nonatomic, copy, nullable) NSArray<NSString *> *loggedMessages;
@property(class, nonatomic, copy, nullable) NSDictionary *customValues;
@property(class, nonatomic, copy, nullable) NSString *userIDValue;
@property(class, nonatomic, assign) NSUInteger deleteUnsentReportsCallCount;
@property(class, nonatomic, assign) NSUInteger sendUnsentReportsCallCount;
/** Last value passed to setCrashlyticsCollectionEnabled:, nil if it was not called. */
@property(class, nonatomic, copy, nullable) NSNumber *collectionEnabledValue;
@property(class, nonatomic, copy, nullable) FIRExceptionModel *lastRecordedExceptionModel;
/** Models whose main-queue save block has run (see recordExceptionModel:). */
@property(class, nonatomic, readonly, copy) NSArray<FIRExceptionModel *> *savedExceptionModels;
/** Called on the main queue right after a save block runs. */
@property(class, nonatomic, copy, nullable) void (^onExceptionModelSaved)(FIRExceptionModel *model);
/** Holds later saves like observers of a pending context-init promise, until fulfillContextInit. */
+ (void)holdContextInit;

/** Dispatches the held saves to the main queue and stops holding new ones. */
+ (void)fulfillContextInit;

+ (void)resetTestState;

@end
