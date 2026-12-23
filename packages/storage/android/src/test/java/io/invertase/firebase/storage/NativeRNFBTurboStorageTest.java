package io.invertase.firebase.storage;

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

import org.junit.Test;

public class NativeRNFBTurboStorageTest {

  // JS sends a root reference as the bucket URL alone, with no slash after the bucket name.
  @Test
  public void getBucketFromUrl_bucketRoot_returnsWholeUrl() {
    assertEquals(
        "gs://example-app.appspot.com",
        NativeRNFBTurboStorage.getBucketFromUrl("gs://example-app.appspot.com"));
  }

  @Test
  public void getBucketFromUrl_fileAtRoot_returnsBucket() {
    assertEquals(
        "gs://example-app.appspot.com",
        NativeRNFBTurboStorage.getBucketFromUrl("gs://example-app.appspot.com/file.txt"));
  }

  @Test
  public void getBucketFromUrl_nestedPath_returnsBucket() {
    assertEquals(
        "gs://example-app.appspot.com",
        NativeRNFBTurboStorage.getBucketFromUrl("gs://example-app.appspot.com/folder/file.txt"));
  }

  @Test
  public void getBucketFromUrl_customBucket_returnsBucket() {
    assertEquals(
        "gs://custom-bucket", NativeRNFBTurboStorage.getBucketFromUrl("gs://custom-bucket"));
    assertEquals(
        "gs://custom-bucket",
        NativeRNFBTurboStorage.getBucketFromUrl("gs://custom-bucket/folder/file.txt"));
  }
}
