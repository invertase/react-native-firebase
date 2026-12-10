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

NS_ASSUME_NONNULL_BEGIN

@interface RNFBMessagingNSNotificationCenter : NSObject

+ (_Nonnull instancetype)sharedInstance;
@property(nonatomic) BOOL isHeadless;

// Writes `isHeadless` to the `isHeadless` app property of the React root views in the app
// delegate window and in every connected window scene. Only an existing key with a different
// value is updated.
- (void)syncRootViewHeadlessProperty;

// The `isHeadless` initial prop for `addCustomPropsToUserProps:withLaunchOptions:`. A remote
// notification launch option in the background is headless. Without it, only scene detection
// (`messaging_ios_scene_headless_detection_enabled` in an app with a scene manifest) reports a
// background app as headless, and then also sets `isHeadless`.
- (BOOL)isHeadlessForInitialPropsWithLaunchOptions:(NSDictionary *_Nullable)launchOptions;

@end

NS_ASSUME_NONNULL_END
