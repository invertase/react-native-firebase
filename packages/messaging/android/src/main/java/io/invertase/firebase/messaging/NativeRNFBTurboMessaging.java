package io.invertase.firebase.messaging;

/*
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

import android.app.Activity;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.os.Bundle;
import android.util.Log;
import androidx.core.app.NotificationManagerCompat;
import com.facebook.fbreact.specs.NativeRNFBTurboMessagingSpec;
import com.facebook.react.bridge.ActivityEventListener;
import com.facebook.react.bridge.Promise;
import com.facebook.react.bridge.ReactApplicationContext;
import com.facebook.react.bridge.ReadableMap;
import com.facebook.react.bridge.WritableMap;
import com.facebook.react.bridge.WritableNativeMap;
import com.google.android.gms.tasks.Tasks;
import com.google.firebase.FirebaseApp;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.RemoteMessage;
import io.invertase.firebase.common.ReactNativeFirebaseEventEmitter;
import io.invertase.firebase.common.ReactNativeFirebaseModule;
import io.invertase.firebase.common.TaskExecutorService;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import javax.annotation.Nullable;

public class NativeRNFBTurboMessaging extends NativeRNFBTurboMessagingSpec
    implements ActivityEventListener {
  private static final String TAG = "Messaging";
  private static final String META_INSTALLATION_ID_ENABLED =
      "firebase_messaging_installation_id_enabled";
  ReadableMap initialNotification = null;
  private final HashMap<String, Boolean> initialNotificationMap = new HashMap<>();
  private final TaskExecutorService executorService;

  public NativeRNFBTurboMessaging(ReactApplicationContext reactContext) {
    super(reactContext);
    executorService = new TaskExecutorService("NativeRNFBTurboMessaging");
    reactContext.addActivityEventListener(this);
  }

  private ExecutorService getExecutor() {
    return executorService.getExecutor();
  }

  /**
   * Reads {@code firebase_messaging_installation_id_enabled} from application meta-data.
   *
   * <p>Manifest {@code android:value="true"} may be stored as a boolean, string, or integer
   * depending on aapt/merge behaviour; {@link Bundle#getBoolean} alone returns the default when the
   * value is not a boolean, so accept boolean, {@code "true"}, and {@code 1}.
   */
  private boolean readInstallationIdEnabled() {
    try {
      ReactApplicationContext context = getReactApplicationContext();
      ApplicationInfo applicationInfo =
          context
              .getPackageManager()
              .getApplicationInfo(context.getPackageName(), PackageManager.GET_META_DATA);
      Bundle metaData = applicationInfo.metaData;
      if (metaData == null || !metaData.containsKey(META_INSTALLATION_ID_ENABLED)) {
        return false;
      }
      Object value = metaData.get(META_INSTALLATION_ID_ENABLED);
      if (value instanceof Boolean) {
        return (Boolean) value;
      }
      if (value instanceof String) {
        return "true".equalsIgnoreCase((String) value) || "1".equals(value);
      }
      if (value instanceof Number) {
        return ((Number) value).intValue() == 1;
      }
      return false;
    } catch (PackageManager.NameNotFoundException | RuntimeException exception) {
      Log.w(TAG, "Unable to read " + META_INSTALLATION_ID_ENABLED + " meta-data", exception);
      return false;
    }
  }

  // Package-private so JVM tests can substitute FirebaseMessaging: Mockito static mocks are
  // thread-bound and register/unregister run on the module executor thread.
  FirebaseMessaging firebaseMessaging() {
    return FirebaseMessaging.getInstance();
  }

  private WritableMap popRemoteMessageMapFromMessagingStore(String messageId) {
    ReactNativeFirebaseMessagingStore messagingStore =
        ReactNativeFirebaseMessagingStoreHelper.getInstance().getMessagingStore();
    WritableMap remoteMessageMap = messagingStore.getFirebaseMessageMap(messageId);
    messagingStore.clearFirebaseMessage(messageId);
    return remoteMessageMap;
  }

  @Override
  protected Map<String, Object> getTypedExportedConstants() {
    final Map<String, Object> constants = new HashMap<>();
    constants.put("isAutoInitEnabled", FirebaseMessaging.getInstance().isAutoInitEnabled());
    constants.put(
        "isDeliveryMetricsExportToBigQueryEnabled",
        FirebaseMessaging.getInstance().deliveryMetricsExportToBigQueryEnabled());
    constants.put(
        "isNotificationDelegationEnabled",
        FirebaseMessaging.getInstance().isNotificationDelegationEnabled());
    constants.put("isInstallationIdEnabled", readInstallationIdEnabled());
    return constants;
  }

  @Override
  public void getDidOpenSettingsForNotification(Promise promise) {
    promise.resolve(false);
  }

  @Override
  public void signalBackgroundMessageHandlerSet() {
    // iOS-only; no-op on Android
  }

  @Override
  public void completeNotificationProcessing(@Nullable String messageId) {
    // iOS-only; no-op on Android
  }

  @Override
  public void getAPNSToken(Promise promise) {
    promise.resolve(null);
  }

  @Override
  public void setAPNSToken(String token, @Nullable String type, Promise promise) {
    promise.resolve(null);
  }

  @Override
  public void getIsHeadless(Promise promise) {
    promise.resolve(false);
  }

  @Override
  public void requestPermission(ReadableMap permissions, Promise promise) {
    promise.resolve(1);
  }

  @Override
  public void registerForRemoteNotifications(Promise promise) {
    promise.resolve(null);
  }

  @Override
  public void unregisterForRemoteNotifications(Promise promise) {
    promise.resolve(null);
  }

  @Override
  public void getInitialNotification(Promise promise) {
    if (initialNotification != null) {
      promise.resolve(initialNotification);
      initialNotification = null;
      return;
    }

    Activity activity = getCurrentActivity();

    if (activity != null) {
      Intent intent = activity.getIntent();

      if (intent != null && intent.getExtras() != null) {
        String messageId = intent.getExtras().getString("google.message_id");
        if (messageId == null) messageId = intent.getExtras().getString("message_id");

        if (messageId != null && initialNotificationMap.get(messageId) == null) {
          WritableMap remoteMessageMap;
          RemoteMessage remoteMessage =
              ReactNativeFirebaseMessagingReceiver.notifications.get(messageId);
          if (remoteMessage == null) {
            remoteMessageMap = popRemoteMessageMapFromMessagingStore(messageId);
          } else {
            remoteMessageMap =
                ReactNativeFirebaseMessagingSerializer.remoteMessageToWritableMap(remoteMessage);
          }
          if (remoteMessageMap != null) {
            promise.resolve(remoteMessageMap);
            initialNotificationMap.put(messageId, true);
            return;
          }
        }
      }
    } else {
      Log.w(
          TAG,
          "Attempt to call getInitialNotification failed. The current activity is not ready, try"
              + " calling the method later in the React lifecycle.");
    }

    promise.resolve(null);
  }

  @Override
  public void setAutoInitEnabled(boolean enabled, Promise promise) {
    Tasks.call(
            getExecutor(),
            () -> {
              FirebaseMessaging.getInstance().setAutoInitEnabled(enabled);
              return null;
            })
        .addOnCompleteListener(
            task -> {
              if (task.isSuccessful()) {
                promise.resolve(FirebaseMessaging.getInstance().isAutoInitEnabled());
              } else {
                ReactNativeFirebaseModule.rejectPromiseWithExceptionMap(
                    promise, task.getException());
              }
            });
  }

  @Override
  public void isNotificationDelegationEnabled(Promise promise) {
    Tasks.call(
            getExecutor(), () -> FirebaseMessaging.getInstance().isNotificationDelegationEnabled())
        .addOnCompleteListener(
            task -> {
              if (task.isSuccessful()) {
                promise.resolve(task.getResult());
              } else {
                ReactNativeFirebaseModule.rejectPromiseWithExceptionMap(
                    promise, task.getException());
              }
            });
  }

  @Override
  public void setNotificationDelegationEnabled(boolean enabled, Promise promise) {
    Tasks.call(
            getExecutor(),
            () -> {
              FirebaseMessaging.getInstance().setNotificationDelegationEnabled(enabled);
              return null;
            })
        .addOnCompleteListener(
            task -> {
              if (task.isSuccessful()) {
                promise.resolve(FirebaseMessaging.getInstance().isNotificationDelegationEnabled());
              } else {
                ReactNativeFirebaseModule.rejectPromiseWithExceptionMap(
                    promise, task.getException());
              }
            });
  }

  @Override
  public void getToken(String appName, String senderId, Promise promise) {
    FirebaseMessaging messagingInstance =
        FirebaseApp.getInstance(appName).get(FirebaseMessaging.class);
    Tasks.call(getExecutor(), () -> Tasks.await(messagingInstance.getToken()))
        .addOnCompleteListener(
            task -> {
              if (task.isSuccessful()) {
                promise.resolve(task.getResult());
              } else {
                ReactNativeFirebaseModule.rejectPromiseWithExceptionMap(
                    promise, task.getException());
              }
            });
  }

  @Override
  public void deleteToken(String appName, String senderId, Promise promise) {
    FirebaseMessaging messagingInstance =
        FirebaseApp.getInstance(appName).get(FirebaseMessaging.class);
    Tasks.call(
            getExecutor(),
            () -> {
              Tasks.await(messagingInstance.deleteToken());
              return null;
            })
        .addOnCompleteListener(
            task -> {
              if (task.isSuccessful()) {
                promise.resolve(task.getResult());
              } else {
                ReactNativeFirebaseModule.rejectPromiseWithExceptionMap(
                    promise, task.getException());
              }
            });
  }

  @Override
  public void register(Promise promise) {
    Tasks.call(
            getExecutor(),
            () -> {
              Tasks.await(firebaseMessaging().register());
              return null;
            })
        .addOnCompleteListener(
            task -> {
              if (task.isSuccessful()) {
                promise.resolve(null);
              } else {
                ReactNativeFirebaseModule.rejectPromiseWithExceptionMap(
                    promise, task.getException());
              }
            });
  }

  @Override
  public void unregister(Promise promise) {
    Tasks.call(
            getExecutor(),
            () -> {
              Tasks.await(firebaseMessaging().unregister());
              return null;
            })
        .addOnCompleteListener(
            task -> {
              if (task.isSuccessful()) {
                promise.resolve(null);
              } else {
                ReactNativeFirebaseModule.rejectPromiseWithExceptionMap(
                    promise, task.getException());
              }
            });
  }

  @Override
  public void hasPermission(Promise promise) {
    Tasks.call(
            getExecutor(),
            () ->
                NotificationManagerCompat.from(getReactApplicationContext())
                    .areNotificationsEnabled())
        .addOnCompleteListener(
            task -> {
              if (task.isSuccessful()) {
                promise.resolve(task.getResult() ? 1 : 0);
              } else {
                ReactNativeFirebaseModule.rejectPromiseWithExceptionMap(
                    promise, task.getException());
              }
            });
  }

  @Override
  public void sendMessage(ReadableMap remoteMessageMap, Promise promise) {
    Tasks.call(
            getExecutor(),
            () -> {
              FirebaseMessaging.getInstance()
                  .send(
                      ReactNativeFirebaseMessagingSerializer.remoteMessageFromReadableMap(
                          remoteMessageMap));
              return null;
            })
        .addOnCompleteListener(
            task -> {
              if (task.isSuccessful()) {
                promise.resolve(task.getResult());
              } else {
                ReactNativeFirebaseModule.rejectPromiseWithExceptionMap(
                    promise, task.getException());
              }
            });
  }

  @Override
  public void subscribeToTopic(String topic, Promise promise) {
    FirebaseMessaging.getInstance()
        .subscribeToTopic(topic)
        .addOnCompleteListener(
            task -> {
              if (task.isSuccessful()) {
                promise.resolve(task.getResult());
              } else {
                ReactNativeFirebaseModule.rejectPromiseWithExceptionMap(
                    promise, task.getException());
              }
            });
  }

  @Override
  public void unsubscribeFromTopic(String topic, Promise promise) {
    FirebaseMessaging.getInstance()
        .unsubscribeFromTopic(topic)
        .addOnCompleteListener(
            task -> {
              if (task.isSuccessful()) {
                promise.resolve(task.getResult());
              } else {
                ReactNativeFirebaseModule.rejectPromiseWithExceptionMap(
                    promise, task.getException());
              }
            });
  }

  @Override
  public void setDeliveryMetricsExportToBigQuery(boolean enabled, Promise promise) {
    Tasks.call(
            getExecutor(),
            () -> {
              FirebaseMessaging.getInstance().setDeliveryMetricsExportToBigQuery(enabled);
              return null;
            })
        .addOnCompleteListener(
            task -> {
              if (task.isSuccessful()) {
                promise.resolve(
                    FirebaseMessaging.getInstance().deliveryMetricsExportToBigQueryEnabled());
              } else {
                ReactNativeFirebaseModule.rejectPromiseWithExceptionMap(
                    promise, task.getException());
              }
            });
  }

  @Override
  public void onActivityResult(Activity activity, int requestCode, int resultCode, Intent data) {
    // noop
  }

  @Override
  public void onNewIntent(Intent intent) {
    if (intent != null && intent.getExtras() != null) {
      String messageId = intent.getExtras().getString("google.message_id");
      if (messageId == null) messageId = intent.getExtras().getString("message_id");

      if (messageId != null) {
        RemoteMessage remoteMessage =
            ReactNativeFirebaseMessagingReceiver.notifications.get(messageId);
        WritableMap remoteMessageMap;

        if (remoteMessage == null) {
          remoteMessageMap = popRemoteMessageMapFromMessagingStore(messageId);
        } else {
          remoteMessageMap =
              ReactNativeFirebaseMessagingSerializer.remoteMessageToWritableMap(remoteMessage);
        }

        if (remoteMessageMap != null) {
          WritableNativeMap newInitialNotification = new WritableNativeMap();
          newInitialNotification.merge(remoteMessageMap);
          initialNotification = newInitialNotification;
          ReactNativeFirebaseMessagingReceiver.notifications.take(messageId);

          ReactNativeFirebaseEventEmitter emitter =
              ReactNativeFirebaseEventEmitter.getSharedInstance();
          emitter.sendEvent(
              ReactNativeFirebaseMessagingSerializer.remoteMessageMapToEvent(
                  remoteMessageMap, true));
        }
      }
    }
  }

  @Override
  public void invalidate() {
    super.invalidate();
    executorService.shutdown();
  }
}
