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

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertNotSame;
import static org.junit.Assert.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.mock;

import android.app.ActivityManager;
import android.app.Application;
import android.content.Intent;
import android.os.Looper;
import com.google.firebase.messaging.RemoteMessage;
import java.lang.reflect.Field;
import java.util.Collections;
import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import org.junit.After;
import org.junit.Before;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.RuntimeEnvironment;
import org.robolectric.shadow.api.Shadow;
import org.robolectric.shadows.ShadowActivityManager;

/**
 * {@link ReactNativeFirebaseMessagingReceiver#onReceive} runs on the main thread, so it must not
 * wait for the notification store: a slow SharedPreferences load there makes Android kill the app
 * with a broadcast ANR.
 */
@RunWith(RobolectricTestRunner.class)
public class ReactNativeFirebaseMessagingReceiverTest {
  private static final long STORE_TIMEOUT_SECONDS = 10;
  private static final String MESSAGE_ID = "receiver-test";

  private final CountDownLatch releaseStore = new CountDownLatch(1);
  private final CountDownLatch storeFinished = new CountDownLatch(1);
  private final ArrayBlockingQueue<Thread> storeThreads = new ArrayBlockingQueue<>(1);
  private Application application;
  private Object defaultStore;

  @Before
  public void setUp() throws Exception {
    application = RuntimeEnvironment.getApplication();
    defaultStore = messagingStoreField().get(ReactNativeFirebaseMessagingStoreHelper.getInstance());
  }

  @After
  public void tearDown() throws Exception {
    releaseStore.countDown();
    boolean finished = storeFinished.await(STORE_TIMEOUT_SECONDS, TimeUnit.SECONDS);
    messagingStoreField().set(ReactNativeFirebaseMessagingStoreHelper.getInstance(), defaultStore);
    ReactNativeFirebaseMessagingReceiver.notifications.take(MESSAGE_ID);
    assertTrue("storeFirebaseMessage did not finish", finished);
  }

  @Test
  public void onReceive_storesNotificationOffTheMainThread() throws Exception {
    ReactNativeFirebaseMessagingStore store = mock(ReactNativeFirebaseMessagingStore.class);
    // Blocks like a stalled SharedPreferences load until tearDown releases it.
    doAnswer(
            invocation -> {
              storeThreads.offer(Thread.currentThread());
              releaseStore.await(STORE_TIMEOUT_SECONDS, TimeUnit.SECONDS);
              storeFinished.countDown();
              return null;
            })
        .when(store)
        .storeFirebaseMessage(any(RemoteMessage.class));
    messagingStoreField().set(ReactNativeFirebaseMessagingStoreHelper.getInstance(), store);
    // No foreground process: the receiver takes the background path, as when a push starts the
    // app in the background.
    ShadowActivityManager activityManager =
        Shadow.extract(application.getSystemService(ActivityManager.class));
    activityManager.setProcesses(Collections.emptyList());

    new ReactNativeFirebaseMessagingReceiver().onReceive(application, notificationIntent());

    assertEquals("onReceive waited for the store", 1, storeFinished.getCount());
    Thread storeThread = storeThreads.poll(STORE_TIMEOUT_SECONDS, TimeUnit.SECONDS);
    assertNotNull("storeFirebaseMessage was not called", storeThread);
    assertNotSame(Looper.getMainLooper().getThread(), storeThread);
  }

  private Intent notificationIntent() {
    return new Intent("com.google.android.c2dm.intent.RECEIVE")
        .setPackage(application.getPackageName())
        .putExtra("google.message_id", MESSAGE_ID)
        .putExtra("gcm.n.e", "1")
        .putExtra("gcm.n.title", "Title");
  }

  private static Field messagingStoreField() throws NoSuchFieldException {
    Field field = ReactNativeFirebaseMessagingStoreHelper.class.getDeclaredField("messagingStore");
    field.setAccessible(true);
    return field;
  }
}
