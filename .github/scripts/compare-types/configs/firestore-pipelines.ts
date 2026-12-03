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

const WINDOW_FUNCTIONS =
  'firebase-js-sdk added window functions (`addWindowFields`, `rank`), still in preview ' +
  'upstream. Not yet implemented in RN Firebase pipelines.';

const DML_STAGES =
  'firebase-js-sdk added DML stages (`insert`, `update`, `upsert`, `delete`). Not yet ' +
  'implemented in RN Firebase pipelines.';

const config: PackageConfig = {
  nameMapping: {},
  missingInRN: [
    {
      name: 'rank',
      reason: WINDOW_FUNCTIONS,
    },
    {
      name: 'AddWindowFieldsStageOptions',
      reason: WINDOW_FUNCTIONS,
    },
    {
      name: 'AliasedWindowFunction',
      reason: WINDOW_FUNCTIONS,
    },
    {
      name: 'DocumentWindowFrame',
      reason: WINDOW_FUNCTIONS,
    },
    {
      name: 'RangeWindowFrame',
      reason: WINDOW_FUNCTIONS,
    },
    {
      name: 'WindowFunction',
      reason: WINDOW_FUNCTIONS,
    },
    {
      name: 'WindowSpec',
      reason: WINDOW_FUNCTIONS,
    },
    {
      name: 'InsertStageOptions',
      reason: DML_STAGES,
    },
    {
      name: 'UpdateStageOptions',
      reason: DML_STAGES,
    },
    {
      name: 'UpsertStageOptions',
      reason: DML_STAGES,
    },
    {
      name: 'DeleteStageOptions',
      reason: DML_STAGES,
    },
    {
      name: 'LiteralsStageOptions',
      reason:
        'firebase-js-sdk added the `literals()` pipeline source, mainly as an input for DML ' +
        'stages. Not yet implemented in RN Firebase pipelines.',
    },
  ],
  extraInRN: [],
  differentShape: [
    {
      name: 'CollectionStageOptions',
      reason:
        'RN Firebase types `collection` as `string | Query` because CollectionReference is a Query in the RN Firestore surface. firebase-js-sdk types it as `string | CollectionReference`.',
    },
    {
      name: 'ExpressionType',
      reason:
        "firebase-js-sdk adds the `'WindowFunction'` member for window functions. " +
        WINDOW_FUNCTIONS,
    },
    {
      name: 'PipelineExecuteOptions',
      reason:
        'firebase-js-sdk adds `atomic` so DML stage writes succeed or fail together. ' + DML_STAGES,
    },
  ],
};

export default config;
