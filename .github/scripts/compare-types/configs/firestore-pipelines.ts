/**
 * Known differences between the firebase-js-sdk Firestore Pipelines API
 * and the @react-native-firebase/firestore pipelines API
 * (imported from "@react-native-firebase/firestore/pipelines").
 *
 * Reference: root node_modules/firebase Firestore Pipelines public types.
 * RN Firebase built types: packages/firestore/dist/typescript/lib/pipelines/*.d.ts
 *
 * Each entry must have a `name` (the export name) and a `reason` explaining
 * why the difference exists. Any difference NOT listed here will cause CI to
 * fail so that new drift is caught and deliberately acknowledged.
 *
 * Sections:
 *  nameMapping     — exports that exist in both but under different names
 *  missingInRN     — JS SDK pipeline exports absent from RN Firebase
 *  extraInRN       — RN Firebase pipeline exports not in the JS SDK
 *  differentShape  — same export name but differing signatures/members
 */

import type { PackageConfig } from '../src/types';

const config: PackageConfig = {
  nameMapping: {},
  missingInRN: [
    {
      name: 'rank',
      reason:
        'firebase-js-sdk 13.4 pipeline window-function API (addFields over a window). Not implemented in RN Firebase Firestore pipelines.',
    },
    {
      name: 'AddWindowFieldsStageOptions',
      reason:
        'firebase-js-sdk 13.4 pipeline window-function API (addFields over a window). Not implemented in RN Firebase Firestore pipelines.',
    },
    {
      name: 'AliasedWindowFunction',
      reason:
        'firebase-js-sdk 13.4 pipeline window-function API (addFields over a window). Not implemented in RN Firebase Firestore pipelines.',
    },
    {
      name: 'DocumentWindowFrame',
      reason:
        'firebase-js-sdk 13.4 pipeline window-function API (addFields over a window). Not implemented in RN Firebase Firestore pipelines.',
    },
    {
      name: 'RangeWindowFrame',
      reason:
        'firebase-js-sdk 13.4 pipeline window-function API (addFields over a window). Not implemented in RN Firebase Firestore pipelines.',
    },
    {
      name: 'WindowFunction',
      reason:
        'firebase-js-sdk 13.4 pipeline window-function API (addFields over a window). Not implemented in RN Firebase Firestore pipelines.',
    },
    {
      name: 'WindowSpec',
      reason:
        'firebase-js-sdk 13.4 pipeline window-function API (addFields over a window). Not implemented in RN Firebase Firestore pipelines.',
    },
    {
      name: 'DeleteStageOptions',
      reason:
        'firebase-js-sdk 13.4 pipeline write stage (insert/update/upsert/delete). Not implemented in RN Firebase Firestore pipelines.',
    },
    {
      name: 'InsertStageOptions',
      reason:
        'firebase-js-sdk 13.4 pipeline write stage (insert/update/upsert/delete). Not implemented in RN Firebase Firestore pipelines.',
    },
    {
      name: 'UpdateStageOptions',
      reason:
        'firebase-js-sdk 13.4 pipeline write stage (insert/update/upsert/delete). Not implemented in RN Firebase Firestore pipelines.',
    },
    {
      name: 'UpsertStageOptions',
      reason:
        'firebase-js-sdk 13.4 pipeline write stage (insert/update/upsert/delete). Not implemented in RN Firebase Firestore pipelines.',
    },
    {
      name: 'LiteralsStageOptions',
      reason:
        'firebase-js-sdk 13.4 options type for the literals pipeline stage. Not implemented in RN Firebase Firestore pipelines.',
    },
  ],
  extraInRN: [],
  differentShape: [
    {
      name: 'ExpressionType',
      reason:
        'firebase-js-sdk 13.4 adds the `WindowFunction` expression type for window functions, which RN Firebase does not implement.',
    },
    {
      name: 'PipelineExecuteOptions',
      reason:
        'firebase-js-sdk 13.4 adds optional `atomic` for pipeline write stages. RN Firebase does not implement pipeline write stages.',
    },
    {
      name: 'CollectionStageOptions',
      reason:
        'RN Firebase types `collection` as `string | Query` because CollectionReference is a Query in the RN Firestore surface. firebase-js-sdk types it as `string | CollectionReference`.',
    },
  ],
};

export default config;
