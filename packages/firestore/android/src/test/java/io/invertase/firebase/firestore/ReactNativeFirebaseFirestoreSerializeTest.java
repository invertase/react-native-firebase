package io.invertase.firebase.firestore;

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
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.mockStatic;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.facebook.react.bridge.Arguments;
import com.facebook.react.bridge.JavaOnlyArray;
import com.facebook.react.bridge.JavaOnlyMap;
import com.facebook.react.bridge.ReadableArray;
import com.facebook.react.bridge.ReadableMap;
import com.facebook.react.bridge.WritableMap;
import com.google.firebase.firestore.DocumentChange;
import com.google.firebase.firestore.DocumentReference;
import com.google.firebase.firestore.DocumentSnapshot;
import com.google.firebase.firestore.MetadataChanges;
import com.google.firebase.firestore.QueryDocumentSnapshot;
import com.google.firebase.firestore.QuerySnapshot;
import com.google.firebase.firestore.SnapshotMetadata;
import java.util.Arrays;
import java.util.Collections;
import java.util.Map;
import org.junit.Test;
import org.mockito.MockedStatic;

/**
 * JVM unit tests for {@link ReactNativeFirebaseFirestoreSerialize} query snapshot serialization
 * (AndroidTest-AD-1). {@link Arguments#createMap()} / {@link Arguments#createArray()} are backed by
 * pure-Java {@link JavaOnlyMap} / {@link JavaOnlyArray} so tests run without SoLoader or
 * Robolectric.
 */
public class ReactNativeFirebaseFirestoreSerializeTest {

  private static QueryDocumentSnapshot mockDocumentSnapshot(String path, String name) {
    QueryDocumentSnapshot snapshot = mock(QueryDocumentSnapshot.class);
    DocumentReference reference = mock(DocumentReference.class);
    SnapshotMetadata metadata = mock(SnapshotMetadata.class);
    Map<String, Object> data = Collections.singletonMap("name", name);

    when(reference.getPath()).thenReturn(path);
    when(metadata.isFromCache()).thenReturn(false);
    when(metadata.hasPendingWrites()).thenReturn(false);
    when(snapshot.getReference()).thenReturn(reference);
    when(snapshot.getMetadata()).thenReturn(metadata);
    when(snapshot.exists()).thenReturn(true);
    when(snapshot.getData(any(DocumentSnapshot.ServerTimestampBehavior.class))).thenReturn(data);
    return snapshot;
  }

  private static DocumentChange mockDocumentChange(
      DocumentChange.Type type, QueryDocumentSnapshot document, int oldIndex, int newIndex) {
    DocumentChange change = mock(DocumentChange.class);
    when(change.getType()).thenReturn(type);
    when(change.getDocument()).thenReturn(document);
    when(change.getOldIndex()).thenReturn(oldIndex);
    when(change.getNewIndex()).thenReturn(newIndex);
    return change;
  }

  private static QuerySnapshot mockQuerySnapshot(
      DocumentSnapshot[] documents, DocumentChange[] changes, DocumentChange[] metadataChanges) {
    QuerySnapshot querySnapshot = mock(QuerySnapshot.class);
    SnapshotMetadata metadata = mock(SnapshotMetadata.class);
    when(metadata.isFromCache()).thenReturn(false);
    when(metadata.hasPendingWrites()).thenReturn(false);
    when(querySnapshot.getMetadata()).thenReturn(metadata);
    when(querySnapshot.getDocuments()).thenReturn(Arrays.asList(documents));
    when(querySnapshot.getDocumentChanges()).thenReturn(Arrays.asList(changes));
    when(querySnapshot.getDocumentChanges(MetadataChanges.INCLUDE))
        .thenReturn(Arrays.asList(metadataChanges));
    return querySnapshot;
  }

  @Test
  public void snapshotToWritableMap_usesDocumentIndexForAddedAndModifiedAndFullDocForRemoved() {
    QueryDocumentSnapshot docB = mockDocumentSnapshot("items/b", "b");
    QueryDocumentSnapshot docA = mockDocumentSnapshot("items/a", "a");
    QueryDocumentSnapshot docC = mockDocumentSnapshot("items/c", "c");

    // Mirrors a single snapshot where `a` is added at intermediate index 0 and `b` is modified to
    // sort ahead of `a`: both have `ni: 0`, while `documents` is `[b, a]` (`di: 0` vs `di: 1`).
    DocumentChange removedChange = mockDocumentChange(DocumentChange.Type.REMOVED, docC, 1, -1);
    DocumentChange addedChange = mockDocumentChange(DocumentChange.Type.ADDED, docA, -1, 0);
    DocumentChange modifiedChange = mockDocumentChange(DocumentChange.Type.MODIFIED, docB, 1, 0);

    QuerySnapshot querySnapshot =
        mockQuerySnapshot(
            new DocumentSnapshot[] {docB, docA},
            new DocumentChange[] {removedChange, addedChange, modifiedChange},
            new DocumentChange[] {removedChange, addedChange, modifiedChange});

    try (MockedStatic<Arguments> arguments = mockStatic(Arguments.class);
        MockedStatic<ReactNativeFirebaseFirestoreCommon> common =
            mockStatic(ReactNativeFirebaseFirestoreCommon.class)) {
      arguments.when(Arguments::createMap).thenAnswer(invocation -> new JavaOnlyMap());
      arguments.when(Arguments::createArray).thenAnswer(invocation -> new JavaOnlyArray());
      common
          .when(
              () ->
                  ReactNativeFirebaseFirestoreCommon.getServerTimestampBehavior(
                      anyString(), anyString()))
          .thenReturn(DocumentSnapshot.ServerTimestampBehavior.NONE);

      WritableMap result =
          ReactNativeFirebaseFirestoreSerialize.snapshotToWritableMap(
              "[DEFAULT]", "(default)", "listener", querySnapshot, MetadataChanges.EXCLUDE);

      assertTrue(result.getBoolean("excludesMetadataChanges"));

      ReadableArray documents = result.getArray("documents");
      assertNotNull(documents);
      assertEquals(2, documents.size());
      assertEquals("items/b", documents.getMap(0).getString("path"));
      assertEquals("items/a", documents.getMap(1).getString("path"));

      ReadableArray changes = result.getArray("changes");
      assertNotNull(changes);
      assertEquals(3, changes.size());

      ReadableMap removedMap = changes.getMap(0);
      assertEquals("r", removedMap.getString("type"));
      assertFalse(removedMap.hasKey("di"));
      assertTrue(removedMap.hasKey("doc"));
      assertEquals("items/c", removedMap.getMap("doc").getString("path"));
      assertEquals(1, removedMap.getInt("oi"));
      assertEquals(-1, removedMap.getInt("ni"));

      ReadableMap addedMap = changes.getMap(1);
      assertEquals("a", addedMap.getString("type"));
      assertTrue(addedMap.hasKey("di"));
      assertEquals(1, addedMap.getInt("di"));
      assertFalse(addedMap.hasKey("doc"));
      assertEquals(-1, addedMap.getInt("oi"));
      assertEquals(0, addedMap.getInt("ni"));

      ReadableMap modifiedMap = changes.getMap(2);
      assertEquals("m", modifiedMap.getString("type"));
      assertTrue(modifiedMap.hasKey("di"));
      assertEquals(0, modifiedMap.getInt("di"));
      assertFalse(modifiedMap.hasKey("doc"));
      assertEquals(1, modifiedMap.getInt("oi"));
      assertEquals(0, modifiedMap.getInt("ni"));

      verify(docA, times(1)).getData(DocumentSnapshot.ServerTimestampBehavior.NONE);
      verify(docB, times(1)).getData(DocumentSnapshot.ServerTimestampBehavior.NONE);
      verify(docC, times(1)).getData(DocumentSnapshot.ServerTimestampBehavior.NONE);
    }
  }

  @Test
  public void snapshotToWritableMap_includeMetadataChanges_usesDocumentIndex() {
    QueryDocumentSnapshot docA = mockDocumentSnapshot("items/a", "a");
    DocumentChange addedChange = mockDocumentChange(DocumentChange.Type.ADDED, docA, -1, 0);
    DocumentChange metadataChange = mockDocumentChange(DocumentChange.Type.MODIFIED, docA, 0, 0);

    QuerySnapshot querySnapshot =
        mockQuerySnapshot(
            new DocumentSnapshot[] {docA},
            new DocumentChange[] {addedChange},
            new DocumentChange[] {addedChange, metadataChange});

    try (MockedStatic<Arguments> arguments = mockStatic(Arguments.class);
        MockedStatic<ReactNativeFirebaseFirestoreCommon> common =
            mockStatic(ReactNativeFirebaseFirestoreCommon.class)) {
      arguments.when(Arguments::createMap).thenAnswer(invocation -> new JavaOnlyMap());
      arguments.when(Arguments::createArray).thenAnswer(invocation -> new JavaOnlyArray());
      common
          .when(
              () ->
                  ReactNativeFirebaseFirestoreCommon.getServerTimestampBehavior(
                      anyString(), anyString()))
          .thenReturn(DocumentSnapshot.ServerTimestampBehavior.NONE);

      WritableMap result =
          ReactNativeFirebaseFirestoreSerialize.snapshotToWritableMap(
              "[DEFAULT]", "(default)", "listener", querySnapshot, MetadataChanges.INCLUDE);

      assertFalse(result.getBoolean("excludesMetadataChanges"));

      ReadableArray changes = result.getArray("changes");
      assertNotNull(changes);
      assertEquals(2, changes.size());

      ReadableMap first = changes.getMap(0);
      assertEquals("a", first.getString("type"));
      assertFalse(first.getBoolean("isMetadataChange"));
      assertEquals(0, first.getInt("di"));
      assertFalse(first.hasKey("doc"));

      ReadableMap second = changes.getMap(1);
      assertEquals("m", second.getString("type"));
      assertTrue(second.getBoolean("isMetadataChange"));
      assertEquals(0, second.getInt("di"));
      assertFalse(second.hasKey("doc"));

      verify(docA, times(1)).getData(DocumentSnapshot.ServerTimestampBehavior.NONE);
    }
  }

  @Test
  public void snapshotToWritableMap_missingDocumentPathFallsBackToInlineDoc() {
    QueryDocumentSnapshot docA = mockDocumentSnapshot("items/a", "a");
    QueryDocumentSnapshot missingDoc = mockDocumentSnapshot("items/missing", "missing");
    DocumentChange modifiedMissing =
        mockDocumentChange(DocumentChange.Type.MODIFIED, missingDoc, 0, 0);

    QuerySnapshot querySnapshot =
        mockQuerySnapshot(
            new DocumentSnapshot[] {docA},
            new DocumentChange[] {modifiedMissing},
            new DocumentChange[] {modifiedMissing});

    try (MockedStatic<Arguments> arguments = mockStatic(Arguments.class);
        MockedStatic<ReactNativeFirebaseFirestoreCommon> common =
            mockStatic(ReactNativeFirebaseFirestoreCommon.class)) {
      arguments.when(Arguments::createMap).thenAnswer(invocation -> new JavaOnlyMap());
      arguments.when(Arguments::createArray).thenAnswer(invocation -> new JavaOnlyArray());
      common
          .when(
              () ->
                  ReactNativeFirebaseFirestoreCommon.getServerTimestampBehavior(
                      anyString(), anyString()))
          .thenReturn(DocumentSnapshot.ServerTimestampBehavior.NONE);

      WritableMap result =
          ReactNativeFirebaseFirestoreSerialize.snapshotToWritableMap(
              "[DEFAULT]", "(default)", "listener", querySnapshot, MetadataChanges.EXCLUDE);

      ReadableArray changes = result.getArray("changes");
      assertNotNull(changes);
      assertEquals(1, changes.size());

      ReadableMap changeMap = changes.getMap(0);
      assertEquals("m", changeMap.getString("type"));
      assertFalse(changeMap.hasKey("di"));
      assertTrue(changeMap.hasKey("doc"));
      assertEquals("items/missing", changeMap.getMap("doc").getString("path"));
    }
  }
}
