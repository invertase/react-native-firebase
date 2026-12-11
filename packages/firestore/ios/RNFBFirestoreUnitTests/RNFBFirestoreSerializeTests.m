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
 */

#import <XCTest/XCTest.h>

#import <Firebase/Firebase.h>
#import "RNFBApp/RNFBPreferences.h"
#import "RNFBFirestoreSerialize.h"

@interface RNFBFirestoreSerializeTests : XCTestCase
@end

@implementation RNFBFirestoreSerializeTests

- (void)setUp {
  [super setUp];
  [RNFBPreferences resetTestState];
}

- (void)tearDown {
  [RNFBPreferences resetTestState];
  [super tearDown];
}

- (FIRDocumentSnapshot *)makeDocumentSnapshotWithPath:(NSString *)path
                                           documentID:(NSString *)documentID
                                                 name:(NSString *)name {
  FIRDocumentReference *reference = [[FIRDocumentReference alloc] init];
  reference.path = path;

  FIRDocumentSnapshot *snapshot = [[FIRDocumentSnapshot alloc] init];
  snapshot.reference = reference;
  snapshot.documentID = documentID;
  snapshot.exists = YES;
  snapshot.stubData = @{@"name" : name};
  return snapshot;
}

- (FIRDocumentChange *)makeDocumentChangeWithType:(FIRDocumentChangeType)type
                                         document:(FIRDocumentSnapshot *)document
                                         oldIndex:(NSUInteger)oldIndex
                                         newIndex:(NSUInteger)newIndex {
  FIRDocumentChange *change = [[FIRDocumentChange alloc] init];
  change.type = type;
  change.document = document;
  change.oldIndex = oldIndex;
  change.newIndex = newIndex;
  return change;
}

- (void)testQuerySnapshotToDictionary_usesDocumentIndexForAddedAndModifiedAndFullDocForRemoved {
  FIRDocumentSnapshot *docB = [self makeDocumentSnapshotWithPath:@"items/b"
                                                      documentID:@"b"
                                                            name:@"b"];
  FIRDocumentSnapshot *docA = [self makeDocumentSnapshotWithPath:@"items/a"
                                                      documentID:@"a"
                                                            name:@"a"];
  FIRDocumentSnapshot *docC = [self makeDocumentSnapshotWithPath:@"items/c"
                                                      documentID:@"c"
                                                            name:@"c"];

  // Mirrors a single snapshot where `a` is added at intermediate index 0 and `b` is modified to
  // sort ahead of `a`: both have `ni: 0`, while `documents` is `[b, a]` (`di: 0` vs `di: 1`).
  FIRDocumentChange *removedChange = [self makeDocumentChangeWithType:FIRDocumentChangeTypeRemoved
                                                             document:docC
                                                             oldIndex:1
                                                             newIndex:NSNotFound];
  FIRDocumentChange *addedChange = [self makeDocumentChangeWithType:FIRDocumentChangeTypeAdded
                                                           document:docA
                                                           oldIndex:NSNotFound
                                                           newIndex:0];
  FIRDocumentChange *modifiedChange = [self makeDocumentChangeWithType:FIRDocumentChangeTypeModified
                                                              document:docB
                                                              oldIndex:1
                                                              newIndex:0];

  FIRQuerySnapshot *querySnapshot = [[FIRQuerySnapshot alloc] init];
  querySnapshot.documents = @[ docB, docA ];
  querySnapshot.documentChanges = @[ removedChange, addedChange, modifiedChange ];

  NSDictionary *result = [RNFBFirestoreSerialize querySnapshotToDictionary:@"listener"
                                                                  snapshot:querySnapshot
                                                    includeMetadataChanges:NO
                                                                   appName:@"[DEFAULT]"
                                                                databaseId:@"(default)"];

  XCTAssertEqualObjects(result[@"excludesMetadataChanges"], @YES);

  NSArray<NSDictionary *> *documents = result[@"documents"];
  XCTAssertEqual(documents.count, 2U);
  XCTAssertEqualObjects(documents[0][@"path"], @"items/b");
  XCTAssertEqualObjects(documents[1][@"path"], @"items/a");

  NSArray<NSDictionary *> *changes = result[@"changes"];
  XCTAssertEqual(changes.count, 3U);

  NSDictionary *removedMap = changes[0];
  XCTAssertEqualObjects(removedMap[@"type"], @"r");
  XCTAssertNil(removedMap[@"di"]);
  XCTAssertEqualObjects(removedMap[@"doc"][@"path"], @"items/c");
  XCTAssertEqualObjects(removedMap[@"oi"], @1);
  XCTAssertEqualObjects(removedMap[@"ni"], @(-1));

  NSDictionary *addedMap = changes[1];
  XCTAssertEqualObjects(addedMap[@"type"], @"a");
  XCTAssertEqualObjects(addedMap[@"di"], @1);
  XCTAssertNil(addedMap[@"doc"]);
  XCTAssertEqualObjects(addedMap[@"oi"], @(-1));
  XCTAssertEqualObjects(addedMap[@"ni"], @0);

  NSDictionary *modifiedMap = changes[2];
  XCTAssertEqualObjects(modifiedMap[@"type"], @"m");
  XCTAssertEqualObjects(modifiedMap[@"di"], @0);
  XCTAssertNil(modifiedMap[@"doc"]);
  XCTAssertEqualObjects(modifiedMap[@"oi"], @1);
  XCTAssertEqualObjects(modifiedMap[@"ni"], @0);

  XCTAssertEqual(docA.dataReadCount, 1U);
  XCTAssertEqual(docB.dataReadCount, 1U);
  XCTAssertEqual(docC.dataReadCount, 1U);
}

- (void)testQuerySnapshotToDictionary_includeMetadataChanges_usesDocumentIndex {
  FIRDocumentSnapshot *docA = [self makeDocumentSnapshotWithPath:@"items/a"
                                                      documentID:@"a"
                                                            name:@"a"];
  FIRDocumentChange *addedChange = [self makeDocumentChangeWithType:FIRDocumentChangeTypeAdded
                                                           document:docA
                                                           oldIndex:NSNotFound
                                                           newIndex:0];
  FIRDocumentChange *metadataChange = [self makeDocumentChangeWithType:FIRDocumentChangeTypeModified
                                                              document:docA
                                                              oldIndex:0
                                                              newIndex:0];

  FIRQuerySnapshot *querySnapshot = [[FIRQuerySnapshot alloc] init];
  querySnapshot.documents = @[ docA ];
  querySnapshot.documentChanges = @[ addedChange ];
  querySnapshot.metadataDocumentChanges = @[ addedChange, metadataChange ];

  NSDictionary *result = [RNFBFirestoreSerialize querySnapshotToDictionary:@"listener"
                                                                  snapshot:querySnapshot
                                                    includeMetadataChanges:YES
                                                                   appName:@"[DEFAULT]"
                                                                databaseId:@"(default)"];

  XCTAssertEqualObjects(result[@"excludesMetadataChanges"], @NO);

  NSArray<NSDictionary *> *changes = result[@"changes"];
  XCTAssertEqual(changes.count, 2U);

  XCTAssertEqualObjects(changes[0][@"type"], @"a");
  XCTAssertEqualObjects(changes[0][@"isMetadataChange"], @NO);
  XCTAssertEqualObjects(changes[0][@"di"], @0);
  XCTAssertNil(changes[0][@"doc"]);

  XCTAssertEqualObjects(changes[1][@"type"], @"m");
  XCTAssertEqualObjects(changes[1][@"isMetadataChange"], @YES);
  XCTAssertEqualObjects(changes[1][@"di"], @0);
  XCTAssertNil(changes[1][@"doc"]);

  XCTAssertEqual(docA.dataReadCount, 1U);
}

- (void)testQuerySnapshotToDictionary_missingDocumentPathFallsBackToInlineDoc {
  FIRDocumentSnapshot *docA = [self makeDocumentSnapshotWithPath:@"items/a"
                                                      documentID:@"a"
                                                            name:@"a"];
  FIRDocumentSnapshot *missingDoc = [self makeDocumentSnapshotWithPath:@"items/missing"
                                                            documentID:@"missing"
                                                                  name:@"missing"];
  FIRDocumentChange *modifiedMissing =
      [self makeDocumentChangeWithType:FIRDocumentChangeTypeModified
                              document:missingDoc
                              oldIndex:0
                              newIndex:0];

  FIRQuerySnapshot *querySnapshot = [[FIRQuerySnapshot alloc] init];
  querySnapshot.documents = @[ docA ];
  querySnapshot.documentChanges = @[ modifiedMissing ];

  NSDictionary *result = [RNFBFirestoreSerialize querySnapshotToDictionary:@"listener"
                                                                  snapshot:querySnapshot
                                                    includeMetadataChanges:NO
                                                                   appName:@"[DEFAULT]"
                                                                databaseId:@"(default)"];

  NSArray<NSDictionary *> *changes = result[@"changes"];
  XCTAssertEqual(changes.count, 1U);
  XCTAssertEqualObjects(changes[0][@"type"], @"m");
  XCTAssertNil(changes[0][@"di"]);
  XCTAssertEqualObjects(changes[0][@"doc"][@"path"], @"items/missing");
}

- (void)testDocumentChangeToDictionary_publicSelectorIncludesInlineDoc {
  FIRDocumentSnapshot *docA = [self makeDocumentSnapshotWithPath:@"items/a"
                                                      documentID:@"a"
                                                            name:@"a"];
  FIRDocumentChange *addedChange = [self makeDocumentChangeWithType:FIRDocumentChangeTypeAdded
                                                           document:docA
                                                           oldIndex:NSNotFound
                                                           newIndex:0];

  NSDictionary *changeMap = [RNFBFirestoreSerialize documentChangeToDictionary:addedChange
                                                              isMetadataChange:NO
                                                                       appName:@"[DEFAULT]"
                                                                    databaseId:@"(default)"];

  XCTAssertEqualObjects(changeMap[@"type"], @"a");
  XCTAssertNil(changeMap[@"di"]);
  XCTAssertEqualObjects(changeMap[@"doc"][@"path"], @"items/a");
  XCTAssertEqualObjects(changeMap[@"oi"], @(-1));
  XCTAssertEqualObjects(changeMap[@"ni"], @0);
}

@end
