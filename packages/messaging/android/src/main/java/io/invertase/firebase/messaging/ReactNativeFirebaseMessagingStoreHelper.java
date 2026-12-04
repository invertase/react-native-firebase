package io.invertase.firebase.messaging;

public class ReactNativeFirebaseMessagingStoreHelper {

  // Created when the class loads: the receiver's store thread and the notification-open paths
  // call getInstance() from different threads.
  private static final ReactNativeFirebaseMessagingStoreHelper _instance =
      new ReactNativeFirebaseMessagingStoreHelper();

  private final ReactNativeFirebaseMessagingStore messagingStore;

  private ReactNativeFirebaseMessagingStoreHelper() {
    messagingStore = new ReactNativeFirebaseMessagingStoreImpl();
  }

  public static ReactNativeFirebaseMessagingStoreHelper getInstance() {
    return _instance;
  }

  public ReactNativeFirebaseMessagingStore getMessagingStore() {
    return messagingStore;
  }
}
