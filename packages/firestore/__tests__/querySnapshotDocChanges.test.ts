import { describe, expect, it } from '@jest/globals';

import FirestoreQuerySnapshot, {
  type QuerySnapshotNativeData,
} from '../lib/FirestoreQuerySnapshot';
import type { Query } from '../lib/FirestoreQuery';
import type { DocumentData, FirestoreDataConverter } from '../lib/types/firestore';
import { getTypeMapInt } from '../lib/utils/typemap';
import type { FirestoreInternal } from '../lib/types/internal';

const firestore = {
  _settings: { ignoreUndefinedProperties: false },
} as unknown as FirestoreInternal;
const query = {} as Query;

function nativeDocument(
  id: string,
  metadata: [boolean, boolean] = [false, false],
): QuerySnapshotNativeData['documents'][0] {
  return {
    path: `items/${id}`,
    exists: true,
    metadata,
    data: { name: getTypeMapInt('string', id) },
  };
}

function changesOf(
  nativeData: QuerySnapshotNativeData,
  options?: { includeMetadataChanges?: boolean },
  converter: FirestoreDataConverter<DocumentData, DocumentData> | null = null,
): unknown[] {
  const snapshot = new FirestoreQuerySnapshot(firestore, query, nativeData, converter);
  return snapshot
    .docChanges(options)
    .map(change => [
      change.type,
      change.doc.id,
      change.doc.data(),
      change.oldIndex,
      change.newIndex,
    ]);
}

describe('QuerySnapshot.docChanges()', function () {
  it('takes an added or modified document from `documents` by `di` even when `di` differs from `ni`', function () {
    // Mirrors a single snapshot where `a` is added at intermediate index 0 and `b` is modified to
    // sort ahead of `a`: both have `ni: 0`, while `documents` is `[b, a]` (`di: 0` vs `di: 1`).
    expect(
      changesOf({
        source: 'listener',
        excludesMetadataChanges: true,
        metadata: [false, false],
        documents: [nativeDocument('b'), nativeDocument('a')],
        changes: [
          { type: 'r', doc: nativeDocument('c'), ni: -1, oi: 1, isMetadataChange: false },
          { type: 'a', di: 1, ni: 0, oi: -1, isMetadataChange: false },
          { type: 'm', di: 0, ni: 0, oi: 1, isMetadataChange: false },
        ],
      }),
    ).toEqual([
      ['removed', 'c', { name: 'c' }, 1, -1],
      ['added', 'a', { name: 'a' }, -1, 0],
      ['modified', 'b', { name: 'b' }, 1, 0],
    ]);
  });

  it('resolves indexed metadata-only changes when includeMetadataChanges is true', function () {
    const nativeData: QuerySnapshotNativeData = {
      source: 'listener',
      excludesMetadataChanges: false,
      metadata: [false, false],
      documents: [nativeDocument('a', [false, false])],
      changes: [{ type: 'm', di: 0, ni: 0, oi: 0, isMetadataChange: true }],
    };

    expect(changesOf(nativeData)).toEqual([]);
    expect(changesOf(nativeData, { includeMetadataChanges: true })).toEqual([
      ['modified', 'a', { name: 'a' }, 0, 0],
    ]);
  });

  it('applies a FirestoreDataConverter to indexed change documents', function () {
    const converter: FirestoreDataConverter<DocumentData, DocumentData> = {
      toFirestore: value => value,
      fromFirestore: snapshot => ({ upper: String(snapshot.data()?.name).toUpperCase() }),
    };

    expect(
      changesOf(
        {
          source: 'get',
          excludesMetadataChanges: true,
          metadata: [false, false],
          documents: [nativeDocument('a')],
          changes: [{ type: 'a', di: 0, ni: 0, oi: -1, isMetadataChange: false }],
        },
        undefined,
        converter,
      ),
    ).toEqual([['added', 'a', { upper: 'A' }, -1, 0]]);
  });

  it('reads a change that carries its own document', function () {
    expect(
      changesOf({
        source: 'get',
        excludesMetadataChanges: true,
        metadata: [false, false],
        documents: [nativeDocument('a'), nativeDocument('b')],
        changes: [
          { type: 'a', doc: nativeDocument('a'), ni: 0, oi: -1, isMetadataChange: false },
          { type: 'm', doc: nativeDocument('b'), di: 0, ni: 1, oi: 1, isMetadataChange: false },
        ],
      }),
    ).toEqual([
      ['added', 'a', { name: 'a' }, -1, 0],
      ['modified', 'b', { name: 'b' }, 1, 1],
    ]);
  });

  it('throws a clear error when `di` references a missing document', function () {
    expect(() =>
      changesOf({
        source: 'listener',
        excludesMetadataChanges: true,
        metadata: [false, false],
        documents: [nativeDocument('a')],
        changes: [{ type: 'a', di: 1, ni: 0, oi: -1, isMetadataChange: false }],
      }),
    ).toThrow('firebase.firestore() QuerySnapshot: change references missing document index 1.');

    expect(() =>
      changesOf({
        source: 'listener',
        excludesMetadataChanges: true,
        metadata: [false, false],
        documents: [nativeDocument('a')],
        changes: [{ type: 'm', di: -1, ni: 0, oi: 0, isMetadataChange: false }],
      }),
    ).toThrow('firebase.firestore() QuerySnapshot: change references missing document index -1.');
  });
});
