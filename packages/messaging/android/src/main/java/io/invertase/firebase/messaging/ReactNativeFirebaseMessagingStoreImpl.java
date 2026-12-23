package io.invertase.firebase.messaging;

import static io.invertase.firebase.messaging.JsonConvert.jsonToReact;
import static io.invertase.firebase.messaging.JsonConvert.reactToJSON;
import static io.invertase.firebase.messaging.ReactNativeFirebaseMessagingSerializer.remoteMessageFromReadableMap;
import static io.invertase.firebase.messaging.ReactNativeFirebaseMessagingSerializer.remoteMessageToWritableMap;

import android.util.Log;
import com.facebook.react.bridge.WritableMap;
import com.google.firebase.messaging.RemoteMessage;
import io.invertase.firebase.common.ReactNativeFirebaseJSON;
import io.invertase.firebase.common.ReactNativeFirebaseMeta;
import io.invertase.firebase.common.ReactNativeFirebasePreferences;
import io.invertase.firebase.common.UniversalFirebasePreferences;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import org.json.JSONException;
import org.json.JSONObject;

public class ReactNativeFirebaseMessagingStoreImpl implements ReactNativeFirebaseMessagingStore {

  private static final String TAG = "RNFirebaseMsgStore";
  private static final String KEY_MAX_STORED_NOTIFICATIONS = "messaging_max_stored_notifications";
  private static final String S_KEY_ALL_NOTIFICATION_IDS = "all_notification_ids";
  private static final int DEFAULT_MAX_SIZE_NOTIFICATIONS = 100;
  private final String DELIMITER = ",";
  private static volatile int maxNotificationSize = -1;
  // The receiver stores messages on a background thread while opening a notification clears
  // them on other threads. Serialize the updates to stored messages and their ID list.
  private static final Object STORE_LOCK = new Object();

  private static int resolveMaxNotificationSize() {
    int maxSize = DEFAULT_MAX_SIZE_NOTIFICATIONS;
    String source = "default";
    ReactNativeFirebaseJSON json = ReactNativeFirebaseJSON.getSharedInstance();
    ReactNativeFirebaseMeta meta = ReactNativeFirebaseMeta.getSharedInstance();
    ReactNativeFirebasePreferences prefs = ReactNativeFirebasePreferences.getSharedInstance();

    try {
      if (prefs.contains(KEY_MAX_STORED_NOTIFICATIONS)) {
        maxSize = prefs.getIntValue(KEY_MAX_STORED_NOTIFICATIONS, DEFAULT_MAX_SIZE_NOTIFICATIONS);
        source = "SharedPreferences";
      } else if (json.contains(KEY_MAX_STORED_NOTIFICATIONS)) {
        maxSize = json.getIntValue(KEY_MAX_STORED_NOTIFICATIONS, DEFAULT_MAX_SIZE_NOTIFICATIONS);
        source = "firebase.json";
      } else if (meta.contains(KEY_MAX_STORED_NOTIFICATIONS)) {
        maxSize = meta.getIntValue(KEY_MAX_STORED_NOTIFICATIONS, DEFAULT_MAX_SIZE_NOTIFICATIONS);
        source = "AndroidManifest";
      }

      Log.d(TAG, "messaging_max_stored_notifications: " + maxSize + " (from " + source + ")");
      return maxSize;
    } catch (Exception e) {
      Log.w(
          TAG,
          "Error resolving max notification size, using default: " + DEFAULT_MAX_SIZE_NOTIFICATIONS,
          e);
      return DEFAULT_MAX_SIZE_NOTIFICATIONS;
    }
  }

  private static int getMaxNotificationSize() {
    if (maxNotificationSize == -1) {
      maxNotificationSize = resolveMaxNotificationSize();
    }
    return maxNotificationSize;
  }

  @Override
  public void storeFirebaseMessage(RemoteMessage remoteMessage) {
    synchronized (STORE_LOCK) {
      UniversalFirebasePreferences preferences = UniversalFirebasePreferences.getSharedInstance();
      int limit = getMaxNotificationSize();
      String notificationIds = preferences.getStringValue(S_KEY_ALL_NOTIFICATION_IDS, "");
      List<String> allNotificationList = convertToArray(notificationIds);
      int retainedNotificationCount = limit > 0 ? limit - 1 : 0;
      while (!allNotificationList.isEmpty()
          && allNotificationList.size() > retainedNotificationCount) {
        clearFirebaseMessage(allNotificationList.get(0));
        allNotificationList.remove(0);
      }

      if (limit <= 0) {
        return;
      }

      try {
        String remoteMessageString =
            reactToJSON(remoteMessageToWritableMap(remoteMessage)).toString();

        notificationIds = preferences.getStringValue(S_KEY_ALL_NOTIFICATION_IDS, "");
        preferences.setStringValue(remoteMessage.getMessageId(), remoteMessageString);
        notificationIds += remoteMessage.getMessageId() + DELIMITER;
        preferences.setStringValue(S_KEY_ALL_NOTIFICATION_IDS, notificationIds);
      } catch (JSONException e) {
        e.printStackTrace();
      }
    }
  }

  @Deprecated
  @Override
  public RemoteMessage getFirebaseMessage(String remoteMessageId) {
    WritableMap messageMap = getFirebaseMessageMap(remoteMessageId);
    if (messageMap != null) {
      if (!messageMap.hasKey("to")) {
        messageMap.putString("to", remoteMessageId);
      }
      return remoteMessageFromReadableMap(messageMap);
    }
    return null;
  }

  @Override
  public WritableMap getFirebaseMessageMap(String remoteMessageId) {
    String remoteMessageString =
        UniversalFirebasePreferences.getSharedInstance().getStringValue(remoteMessageId, null);
    if (remoteMessageString != null) {
      try {
        WritableMap remoteMessageMap = jsonToReact(new JSONObject(remoteMessageString));
        return remoteMessageMap;
      } catch (JSONException e) {
        e.printStackTrace();
      }
    }
    return null;
  }

  @Override
  public void clearFirebaseMessage(String remoteMessageId) {
    synchronized (STORE_LOCK) {
      UniversalFirebasePreferences preferences = UniversalFirebasePreferences.getSharedInstance();
      preferences.remove(remoteMessageId).apply();
      String notificationIds = preferences.getStringValue(S_KEY_ALL_NOTIFICATION_IDS, "");
      if (!notificationIds.isEmpty()) {
        notificationIds = removeRemoteMessageId(remoteMessageId, notificationIds);
        preferences.setStringValue(S_KEY_ALL_NOTIFICATION_IDS, notificationIds);
      }
    }
  }

  private String removeRemoteMessageId(String remoteMessageId, String notificationIds) {
    StringBuilder remainingIds = new StringBuilder(notificationIds.length());
    for (String notificationId : convertToArray(notificationIds)) {
      if (!notificationId.equals(remoteMessageId)) {
        remainingIds.append(notificationId).append(DELIMITER);
      }
    }
    return remainingIds.toString();
  }

  private List<String> convertToArray(String string) {
    if (string.isEmpty()) {
      return new ArrayList<>();
    }
    return new ArrayList<>(Arrays.asList(string.split(DELIMITER)));
  }
}
