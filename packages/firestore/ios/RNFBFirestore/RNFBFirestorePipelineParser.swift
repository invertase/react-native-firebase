/**
 * Copyright (c) 2016-present Invertase Limited & Contributors
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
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

import FirebaseFirestore
import Foundation

struct RNFBFirestoreParsedPipelineRequest {
  let source: RNFBFirestoreParsedPipelineSource
  let stages: [RNFBFirestoreParsedPipelineStage]
  let options: RNFBFirestoreParsedPipelineExecuteOptions
}

struct RNFBFirestoreParsedPipelineSource {
  let sourceType: String
  let path: String?
  let collectionId: String?
  let documents: [String]
  let queryType: String?
  let query: RNFBFirestoreParsedQuerySource?
  let rawOptions: [String: Any]?
}

struct RNFBFirestoreParsedQuerySource {
  let filters: [RNFBFirestoreParsedValueNode]
  let orders: [RNFBFirestoreParsedValueNode]
  let options: [String: RNFBFirestoreParsedValueNode]
}

indirect enum RNFBFirestoreParsedExpressionNode {
  case field(path: String)
  case constant(RNFBFirestoreParsedValueNode)
  case variable(name: String)
  case function(name: String, args: [RNFBFirestoreParsedValueNode])
}

indirect enum RNFBFirestoreParsedValueNode {
  case primitive(Any)
  case list([RNFBFirestoreParsedValueNode])
  case map([String: RNFBFirestoreParsedValueNode])
  case expression(RNFBFirestoreParsedExpressionNode)
}

struct RNFBFirestoreParsedSelectableNode {
  let expression: RNFBFirestoreParsedExpressionNode
  let alias: String?
  let isFlatFieldAlias: Bool
}

struct RNFBFirestoreParsedOrderingNode {
  let expression: RNFBFirestoreParsedExpressionNode
  let descending: Bool
  let fieldShortcut: Bool
}

struct RNFBFirestoreParsedAggregateNode {
  let kind: String
  let alias: String
  let primaryValue: RNFBFirestoreParsedValueNode?
  let args: [RNFBFirestoreParsedValueNode]
}

enum RNFBFirestoreParsedPipelineStage {
  case whereStage(RNFBFirestoreParsedWhereStage)
  case selectStage(RNFBFirestoreParsedSelectStage)
  case addFieldsStage(RNFBFirestoreParsedAddFieldsStage)
  case removeFieldsStage(RNFBFirestoreParsedRemoveFieldsStage)
  case sortStage(RNFBFirestoreParsedSortStage)
  case limitStage(RNFBFirestoreParsedLimitStage)
  case offsetStage(RNFBFirestoreParsedOffsetStage)
  case aggregateStage(RNFBFirestoreParsedAggregateStage)
  case distinctStage(RNFBFirestoreParsedDistinctStage)
  case findNearestStage(RNFBFirestoreParsedFindNearestStage)
  case searchStage(RNFBFirestoreParsedSearchStage)
  case defineStage(RNFBFirestoreParsedDefineStage)
  case replaceWithStage(RNFBFirestoreParsedReplaceWithStage)
  case sampleStage(RNFBFirestoreParsedSampleStage)
  case unionStage(RNFBFirestoreParsedUnionStage)
  case unnestStage(RNFBFirestoreParsedUnnestStage)
  case rawStage(RNFBFirestoreParsedRawStage)

  var stageName: String {
    switch self {
    case .whereStage: return "where"
    case .selectStage: return "select"
    case .addFieldsStage: return "addFields"
    case .removeFieldsStage: return "removeFields"
    case .sortStage: return "sort"
    case .limitStage: return "limit"
    case .offsetStage: return "offset"
    case .aggregateStage: return "aggregate"
    case .distinctStage: return "distinct"
    case .findNearestStage: return "findNearest"
    case .searchStage: return "search"
    case .defineStage: return "define"
    case .replaceWithStage: return "replaceWith"
    case .sampleStage: return "sample"
    case .unionStage: return "union"
    case .unnestStage: return "unnest"
    case .rawStage: return "rawStage"
    }
  }
}

struct RNFBFirestoreParsedPipelineExecuteOptions {
  let indexMode: String?
  let rawOptions: [String: Any]?

  var isEmpty: Bool {
    indexMode == nil && rawOptions == nil
  }
}

struct RNFBFirestoreParsedWhereStage {
  let condition: RNFBFirestoreParsedExpressionNode
}

struct RNFBFirestoreParsedSelectStage {
  let selections: [RNFBFirestoreParsedSelectableNode]
}

struct RNFBFirestoreParsedAddFieldsStage {
  let fields: [RNFBFirestoreParsedSelectableNode]
}

struct RNFBFirestoreParsedRemoveFieldsStage {
  let fields: [String]
}

struct RNFBFirestoreParsedSortStage {
  let orderings: [RNFBFirestoreParsedOrderingNode]
}

struct RNFBFirestoreParsedLimitStage {
  let limit: Any
}

struct RNFBFirestoreParsedOffsetStage {
  let offset: Any
}

struct RNFBFirestoreParsedAggregateStage {
  let accumulators: [RNFBFirestoreParsedAggregateNode]
  let groups: [RNFBFirestoreParsedSelectableNode]
}

struct RNFBFirestoreParsedDistinctStage {
  let groups: [RNFBFirestoreParsedSelectableNode]
}

struct RNFBFirestoreParsedFindNearestStage {
  let field: RNFBFirestoreParsedExpressionNode
  let vectorValue: RNFBFirestoreParsedValueNode
  let distanceMeasure: String
  let limit: NSNumber?
  let distanceField: RNFBFirestoreParsedExpressionNode?
}

struct RNFBFirestoreParsedSearchStage {
  let query: RNFBFirestoreParsedExpressionNode
  let languageCode: String?
  let retrievalDepth: NSNumber?
  let sort: [RNFBFirestoreParsedOrderingNode]
  let offset: NSNumber?
  let limit: NSNumber?
  let addFields: [RNFBFirestoreParsedSelectableNode]
}

struct RNFBFirestoreParsedDefineStage {
  let variables: [RNFBFirestoreParsedSelectableNode]
}

struct RNFBFirestoreParsedReplaceWithStage {
  let value: RNFBFirestoreParsedExpressionNode
}

struct RNFBFirestoreParsedSampleStage {
  let documents: NSNumber?
  let percentage: NSNumber?
}

struct RNFBFirestoreParsedUnionStage {
  let other: RNFBFirestoreParsedPipelineRequest
}

struct RNFBFirestoreParsedUnnestStage {
  let selectable: RNFBFirestoreParsedSelectableNode
  let indexField: RNFBFirestoreParsedExpressionNode?
}

struct RNFBFirestoreParsedRawStage {
  let name: String
  let params: Any?
  let options: [String: Any]?
}

enum RNFBFirestorePipelineParser {
  private static let sourceTypes: Set<String> = [
    "collection", "collectionGroup", "database", "documents", "query", "subcollection",
  ]

  private static let knownStages: Set<String> = [
    "where", "select", "addFields", "removeFields", "sort", "limit", "offset",
    "aggregate", "distinct", "findNearest", "search", "define", "replaceWith", "sample", "union", "unnest", "rawStage",
  ]

  private final class ParsedPipelineRequestBox {
    var value: RNFBFirestoreParsedPipelineRequest?
  }

  private final class ParsedValueNodeBox {
    var value: RNFBFirestoreParsedValueNode?
  }

  private final class ParsedExpressionNodeBox {
    var value: RNFBFirestoreParsedExpressionNode?
  }

  private enum PendingParsedStage {
    case ready(RNFBFirestoreParsedPipelineStage)
    case union(ParsedPipelineRequestBox)
  }

  private enum PipelineParseFrame {
    case enter(
      pipeline: [String: Any],
      options: [String: Any]?,
      box: ParsedPipelineRequestBox
    )
    case exit(
      source: RNFBFirestoreParsedPipelineSource,
      stages: [PendingParsedStage],
      options: RNFBFirestoreParsedPipelineExecuteOptions,
      box: ParsedPipelineRequestBox
    )
  }

  private enum QuerySourceValueParseFrame {
    case enter(
      Any,
      ParsedValueNodeBox
    )
    case exitList(
      ParsedValueNodeBox,
      [ParsedValueNodeBox]
    )
    case exitMap(
      ParsedValueNodeBox,
      [(String, ParsedValueNodeBox)]
    )
  }

  private enum ExpressionValueParseFrame {
    case expressionEnter(
      Any,
      ParsedExpressionNodeBox,
      String
    )
    case expressionValueExit(
      ParsedValueNodeBox,
      ParsedExpressionNodeBox,
      String
    )
    case expressionConstantExit(
      ParsedExpressionNodeBox,
      ParsedValueNodeBox,
      String
    )
    case expressionFunctionExit(
      ParsedExpressionNodeBox,
      String,
      [ParsedValueNodeBox],
      String
    )
    case expressionOperatorLogicalExit(
      ParsedExpressionNodeBox,
      String,
      [ParsedExpressionNodeBox],
      String
    )
    case expressionOperatorBinaryExit(
      ParsedExpressionNodeBox,
      String,
      ParsedExpressionNodeBox,
      ParsedValueNodeBox,
      String
    )
    case valueEnter(
      Any,
      ParsedValueNodeBox,
      String
    )
    case valueListExit(
      ParsedValueNodeBox,
      [ParsedValueNodeBox],
      String
    )
    case valueMapExit(
      ParsedValueNodeBox,
      [(String, ParsedValueNodeBox)],
      String
    )
  }

  private struct StageDescriptor {
    let name: String
    let options: [String: Any]
  }

  static func parse(
    pipeline: NSDictionary?,
    options: NSDictionary?
  ) throws -> RNFBFirestoreParsedPipelineRequest {
    guard let pipeline = pipeline as? [String: Any] else {
      throw PipelineValidationError("pipelineExecute() expected a pipeline object.")
    }

    return try parsePipelineMap(pipeline, options: options as? [String: Any])
  }

  static func parsePipelineMap(
    _ pipeline: [String: Any],
    options: [String: Any]? = nil
  ) throws -> RNFBFirestoreParsedPipelineRequest {
    let rootBox = ParsedPipelineRequestBox()
    var stack: [PipelineParseFrame] = [
      .enter(pipeline: pipeline, options: options, box: rootBox),
    ]

    while let frame = stack.popLast() {
      switch frame {
      case let .enter(pipeline, options, box):
        let source = try parseSource(requireMap(pipeline, key: "source", fieldName: "pipeline.source"))
        let stageMaps = try requireStageArray(pipeline, key: "stages", fieldName: "pipeline.stages")
        let executeOptions = try parseOptions(options)
        var stages: [PendingParsedStage] = []
        var nestedPipelines: [([String: Any], ParsedPipelineRequestBox)] = []
        stages.reserveCapacity(stageMaps.count)

        for (index, stage) in stageMaps.enumerated() {
          let fieldName = "pipeline.stages[\(index)]"
          let descriptor = try parseStageDescriptor(stage, fieldName: fieldName)
          if descriptor.name == "union" {
            let childBox = ParsedPipelineRequestBox()
            stages.append(.union(childBox))
            nestedPipelines.append((
              try requireMap(descriptor.options, key: "other", fieldName: "\(fieldName).options.other"),
              childBox
            ))
          } else {
            stages.append(.ready(try parseStage(
              stageName: descriptor.name,
              options: descriptor.options,
              fieldName: fieldName
            )))
          }
        }

        stack.append(.exit(
          source: source,
          stages: stages,
          options: executeOptions,
          box: box
        ))

        for (nestedPipeline, childBox) in nestedPipelines.reversed() {
          stack.append(.enter(pipeline: nestedPipeline, options: nil, box: childBox))
        }
      case let .exit(source, pendingStages, options, box):
        var stages: [RNFBFirestoreParsedPipelineStage] = []
        stages.reserveCapacity(pendingStages.count)

        for pendingStage in pendingStages {
          switch pendingStage {
          case let .ready(stage):
            stages.append(stage)
          case let .union(childBox):
            guard let other = childBox.value else {
              throw PipelineValidationError("pipelineExecute() failed to parse nested union pipeline.")
            }
            stages.append(.unionStage(RNFBFirestoreParsedUnionStage(other: other)))
          }
        }

        box.value = RNFBFirestoreParsedPipelineRequest(source: source, stages: stages, options: options)
      }
    }

    guard let request = rootBox.value else {
      throw PipelineValidationError("pipelineExecute() expected a pipeline object.")
    }

    return request
  }

  private static func parseSource(_ source: [String: Any]) throws -> RNFBFirestoreParsedPipelineSource {
    let sourceType = try requireNonEmptyString(source, key: "source", fieldName: "pipeline.source.source")

    guard sourceTypes.contains(sourceType) else {
      throw PipelineValidationError("pipelineExecute() received an unknown source type.")
    }

    switch sourceType {
    case "collection":
      return RNFBFirestoreParsedPipelineSource(
        sourceType: sourceType,
        path: try requireNonEmptyString(source, key: "path", fieldName: "pipeline.source.path"),
        collectionId: nil,
        documents: [],
        queryType: nil,
        query: nil,
        rawOptions: try parseUnsupportedSourceRawOptions(source, sourceType: sourceType)
      )
    case "collectionGroup":
      return RNFBFirestoreParsedPipelineSource(
        sourceType: sourceType,
        path: nil,
        collectionId: try requireNonEmptyString(source, key: "collectionId", fieldName: "pipeline.source.collectionId"),
        documents: [],
        queryType: nil,
        query: nil,
        rawOptions: try parseUnsupportedSourceRawOptions(source, sourceType: sourceType)
      )
    case "database":
      return RNFBFirestoreParsedPipelineSource(
        sourceType: sourceType,
        path: nil,
        collectionId: nil,
        documents: [],
        queryType: nil,
        query: nil,
        rawOptions: try parseUnsupportedSourceRawOptions(source, sourceType: sourceType)
      )
    case "documents":
      let documents = try requireArray(source, key: "documents", fieldName: "pipeline.source.documents")
      guard !documents.isEmpty else {
        throw PipelineValidationError(
          "pipelineExecute() expected pipeline.source.documents to contain at least one document path.")
      }

      let parsedDocuments = try documents.enumerated().map { index, value in
        guard let documentPath = value as? String else {
          throw PipelineValidationError(
            "pipelineExecute() expected pipeline.source.documents entries to be strings.")
        }
        return documentPath
      }

      return RNFBFirestoreParsedPipelineSource(
        sourceType: sourceType,
        path: nil,
        collectionId: nil,
        documents: parsedDocuments,
        queryType: nil,
        query: nil,
        rawOptions: nil
      )
    case "query":
      return RNFBFirestoreParsedPipelineSource(
        sourceType: sourceType,
        path: try requireNonEmptyString(source, key: "path", fieldName: "pipeline.source.path"),
        collectionId: nil,
        documents: [],
        queryType: try requireNonEmptyString(source, key: "queryType", fieldName: "pipeline.source.queryType"),
        query: try parseQuerySource(source),
        rawOptions: nil
      )
    case "subcollection":
      return RNFBFirestoreParsedPipelineSource(
        sourceType: sourceType,
        path: try requireNonEmptyString(source, key: "path", fieldName: "pipeline.source.path"),
        collectionId: nil,
        documents: [],
        queryType: nil,
        query: nil,
        rawOptions: try parseUnsupportedSourceRawOptions(source, sourceType: sourceType)
      )
    default:
      throw PipelineValidationError("pipelineExecute() received an unknown source type.")
    }
  }

  private static func parseQuerySource(_ source: [String: Any]) throws -> RNFBFirestoreParsedQuerySource {
    let filters = try requireArray(source, key: "filters", fieldName: "pipeline.source.filters")
    let orders = try requireArray(source, key: "orders", fieldName: "pipeline.source.orders")
    let options = try requireMap(source, key: "options", fieldName: "pipeline.source.options")

    return RNFBFirestoreParsedQuerySource(
      filters: try filters.enumerated().map { index, value in
        try parseQuerySourceValueNode(value, fieldName: "pipeline.source.filters[\(index)]")
      },
      orders: try orders.enumerated().map { index, value in
        try parseQuerySourceValueNode(value, fieldName: "pipeline.source.orders[\(index)]")
      },
      options: try options.reduce(into: [String: RNFBFirestoreParsedValueNode]()) { result, entry in
        result[entry.key] = try parseQuerySourceValueNode(
          entry.value,
          fieldName: "pipeline.source.options.\(entry.key)"
        )
      }
    )
  }

  private static func parseStageDescriptor(
    _ stage: [String: Any],
    fieldName: String
  ) throws -> StageDescriptor {
    guard let stageName = stage["stage"] as? String else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName).stage to be a string.")
    }

    guard !stageName.isEmpty else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName).stage to be a non-empty string.")
    }

    guard knownStages.contains(stageName) else {
      throw PipelineValidationError("pipelineExecute() received an unknown stage: \(stageName).")
    }

    let options = try requireMap(stage, key: "options", fieldName: "\(fieldName).options")
    return StageDescriptor(name: stageName, options: options)
  }

  private static func parseStage(
    stageName: String,
    options: [String: Any],
    fieldName: String
  ) throws -> RNFBFirestoreParsedPipelineStage {
    switch stageName {
    case "where":
      return .whereStage(RNFBFirestoreParsedWhereStage(
        condition: try parseExpressionNode(
          requireValue(options, key: "condition", fieldName: "\(fieldName).options.condition"),
          fieldName: "\(fieldName).options.condition"
        )
      ))
    case "select":
      return .selectStage(RNFBFirestoreParsedSelectStage(
        selections: try parseSelectableNodes(
          requireArray(options, key: "selections", fieldName: "\(fieldName).options.selections"),
          fieldName: "\(fieldName).options.selections"
        )
      ))
    case "addFields":
      return .addFieldsStage(RNFBFirestoreParsedAddFieldsStage(
        fields: try parseSelectableNodes(
          requireArray(options, key: "fields", fieldName: "\(fieldName).options.fields"),
          fieldName: "\(fieldName).options.fields"
        )
      ))
    case "removeFields":
      return .removeFieldsStage(RNFBFirestoreParsedRemoveFieldsStage(
        fields: try requireStringArray(options, key: "fields", fieldName: "\(fieldName).options.fields")
      ))
    case "sort":
      return .sortStage(RNFBFirestoreParsedSortStage(
        orderings: try parseOrderingNodes(
          requireArray(options, key: "orderings", fieldName: "\(fieldName).options.orderings"),
          fieldName: "\(fieldName).options.orderings"
        )
      ))
    case "limit":
      return .limitStage(RNFBFirestoreParsedLimitStage(
        limit: try requireValue(options, key: "limit", fieldName: "stage.options.limit")
      ))
    case "offset":
      return .offsetStage(RNFBFirestoreParsedOffsetStage(
        offset: try requireValue(options, key: "offset", fieldName: "stage.options.offset")
      ))
    case "aggregate":
      return .aggregateStage(try parseAggregateStage(options, fieldName: "\(fieldName).options"))
    case "distinct":
      return .distinctStage(RNFBFirestoreParsedDistinctStage(
        groups: try parseSelectableNodes(
          requireArray(options, key: "groups", fieldName: "\(fieldName).options.groups"),
          fieldName: "\(fieldName).options.groups"
        )
      ))
    case "findNearest":
      return .findNearestStage(try parseFindNearestStage(options, fieldName: "\(fieldName).options"))
    case "search":
      return .searchStage(try parseSearchStage(options, fieldName: "\(fieldName).options"))
    case "define":
      return .defineStage(try parseDefineStage(options, fieldName: "\(fieldName).options"))
    case "replaceWith":
      return .replaceWithStage(RNFBFirestoreParsedReplaceWithStage(
        value: try parseExpressionNode(
          requireValue(options, key: "map", fieldName: "\(fieldName).options.map"),
          fieldName: "\(fieldName).options.map"
        )
      ))
    case "sample":
      return .sampleStage(try parseSampleStage(options, fieldName: "\(fieldName).options"))
    case "union":
      throw PipelineValidationError("pipelineExecute() failed to parse nested union pipeline.")
    case "unnest":
      return .unnestStage(RNFBFirestoreParsedUnnestStage(
        selectable: try parseSelectableNode(
          requireValue(options, key: "selectable", fieldName: "\(fieldName).options.selectable"),
          fieldName: "\(fieldName).options.selectable"
        ),
        indexField: try optionalExpressionNode(options, key: "indexField", fieldName: "\(fieldName).options.indexField")
      ))
    case "rawStage":
      return .rawStage(RNFBFirestoreParsedRawStage(
        name: try requireNonEmptyString(options, key: "name", fieldName: "\(fieldName).options.name"),
        params: options["params"],
        options: try optionalMap(options, key: "options", fieldName: "\(fieldName).options.options")
      ))
    default:
      throw PipelineValidationError("pipelineExecute() received an unknown stage: \(stageName).")
    }
  }

  private static func parseOptions(_ options: [String: Any]?) throws -> RNFBFirestoreParsedPipelineExecuteOptions {
    guard let options else {
      return RNFBFirestoreParsedPipelineExecuteOptions(indexMode: nil, rawOptions: nil)
    }

    if let indexMode = options["indexMode"], !(indexMode is String) {
      throw PipelineValidationError("pipelineExecute() expected options.indexMode to be a string.")
    }

    if let indexMode = options["indexMode"] as? String {
      guard indexMode == "recommended" else {
        throw PipelineValidationError("pipelineExecute() only supports options.indexMode=\"recommended\".")
      }

      throw PipelineValidationError(
        "pipelineExecute() does not support options.indexMode on iOS because the native Firestore pipeline SDK does not expose execute options.")
    }

    if let rawOptions = options["rawOptions"] {
      guard rawOptions is [String: Any] else {
        throw PipelineValidationError("pipelineExecute() expected options.rawOptions to be an object.")
      }

      throw PipelineValidationError(
        "pipelineExecute() does not support options.rawOptions on iOS because the native Firestore pipeline SDK does not expose execute options.")
    }

    return RNFBFirestoreParsedPipelineExecuteOptions(indexMode: nil, rawOptions: nil)
  }

  private static func parseUnsupportedSourceRawOptions(
    _ source: [String: Any],
    sourceType: String
  ) throws -> [String: Any]? {
    guard let rawOptions = source["rawOptions"] else {
      return nil
    }

    guard rawOptions is [String: Any] else {
      throw PipelineValidationError("pipelineExecute() expected pipeline.source.rawOptions to be an object.")
    }

    throw PipelineValidationError(
      "pipelineExecute() does not support pipeline.source.rawOptions for \(sourceType) on iOS because the native Firestore pipeline SDK does not expose source options.")
  }

  private static func requireMap(
    _ map: [String: Any],
    key: String,
    fieldName: String
  ) throws -> [String: Any] {
    guard let value = map[key] as? [String: Any] else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be an object.")
    }

    return value
  }

  private static func requireStageArray(
    _ map: [String: Any],
    key: String,
    fieldName: String
  ) throws -> [[String: Any]] {
    guard let value = map[key] as? [[String: Any]] else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be an array.")
    }

    return value
  }

  private static func requireArray(
    _ map: [String: Any],
    key: String,
    fieldName: String
  ) throws -> [Any] {
    guard let value = map[key] as? [Any] else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be an array.")
    }

    return value
  }

  private static func requireNonEmptyString(
    _ map: [String: Any],
    key: String,
    fieldName: String
  ) throws -> String {
    guard let value = map[key] as? String else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be a string.")
    }
    guard !value.isEmpty else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be a non-empty string.")
    }
    return value
  }

  private static func requireValue(
    _ map: [String: Any],
    key: String,
    fieldName: String
  ) throws -> Any {
    guard let value = map[key] else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be provided.")
    }

    return value
  }

  private static func optionalMap(
    _ map: [String: Any],
    key: String,
    fieldName: String
  ) throws -> [String: Any]? {
    guard let value = map[key] else {
      return nil
    }

    guard let value = value as? [String: Any] else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be an object.")
    }

    return value
  }

  private static func optionalExpressionNode(
    _ map: [String: Any],
    key: String,
    fieldName: String
  ) throws -> RNFBFirestoreParsedExpressionNode? {
    guard let value = map[key] else {
      return nil
    }

    return try parseExpressionNode(value, fieldName: fieldName)
  }

  private static func requireNumber(
    _ map: [String: Any],
    key: String,
    fieldName: String
  ) throws -> NSNumber {
    guard let value = map[key] as? NSNumber else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be a number.")
    }

    return value
  }

  private static func optionalNumber(
    _ map: [String: Any],
    key: String,
    fieldName: String
  ) throws -> NSNumber? {
    guard let value = map[key] else {
      return nil
    }

    guard let number = value as? NSNumber else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be a number.")
    }

    return number
  }

  private static func optionalString(
    _ map: [String: Any],
    key: String,
    fieldName: String
  ) throws -> String? {
    guard let value = map[key] else {
      return nil
    }

    guard let stringValue = value as? String else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be a string.")
    }

    return stringValue
  }

  private static func requireStringArray(
    _ map: [String: Any],
    key: String,
    fieldName: String
  ) throws -> [String] {
    let values = try requireArray(map, key: key, fieldName: fieldName)
    guard !values.isEmpty else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to contain at least one value.")
    }

    return try values.enumerated().map { index, value in
      guard let stringValue = value as? String else {
        throw PipelineValidationError("pipelineExecute() expected \(fieldName)[\(index)] to be a string.")
      }
      return stringValue
    }
  }

  private static func parseAggregateStage(
    _ options: [String: Any],
    fieldName: String
  ) throws -> RNFBFirestoreParsedAggregateStage {
    let accumulators = try parseAggregateNodes(
      requireArray(options, key: "accumulators", fieldName: "\(fieldName).accumulators"),
      fieldName: "\(fieldName).accumulators"
    )

    let groups: [RNFBFirestoreParsedSelectableNode]
    if options["groups"] != nil {
      groups = try parseSelectableNodes(
        requireArray(options, key: "groups", fieldName: "\(fieldName).groups"),
        fieldName: "\(fieldName).groups",
        requireNonEmpty: false
      )
    } else {
      groups = []
    }

    return RNFBFirestoreParsedAggregateStage(accumulators: accumulators, groups: groups)
  }

  private static func parseFindNearestStage(
    _ options: [String: Any],
    fieldName: String
  ) throws -> RNFBFirestoreParsedFindNearestStage {
    let distanceMeasure = try requireNonEmptyString(
      options,
      key: "distanceMeasure",
      fieldName: "\(fieldName).distanceMeasure"
    )

    return RNFBFirestoreParsedFindNearestStage(
      field: try parseExpressionNode(
        requireValue(options, key: "field", fieldName: "\(fieldName).field"),
        fieldName: "\(fieldName).field"
      ),
      vectorValue: try parseValueNode(
        requireValue(options, key: "vectorValue", fieldName: "\(fieldName).vectorValue"),
        fieldName: "\(fieldName).vectorValue"
      ),
      distanceMeasure: distanceMeasure,
      limit: try optionalNumber(options, key: "limit", fieldName: "\(fieldName).limit"),
      distanceField: try optionalExpressionNode(options, key: "distanceField", fieldName: "\(fieldName).distanceField")
    )
  }

  private static func parseSearchStage(
    _ options: [String: Any],
    fieldName: String
  ) throws -> RNFBFirestoreParsedSearchStage {
    let sort: [RNFBFirestoreParsedOrderingNode]
    if options["sort"] != nil {
      let sortValues = try requireArray(options, key: "sort", fieldName: "\(fieldName).sort")
      sort = try parseOrderingNodes(sortValues, fieldName: "\(fieldName).sort")
    } else {
      sort = []
    }

    let addFields: [RNFBFirestoreParsedSelectableNode]
    if options["addFields"] != nil {
      addFields = try parseSelectableNodes(
        requireArray(options, key: "addFields", fieldName: "\(fieldName).addFields"),
        fieldName: "\(fieldName).addFields",
        requireNonEmpty: false
      )
    } else {
      addFields = []
    }

    return RNFBFirestoreParsedSearchStage(
      query: try parseExpressionNode(
        requireValue(options, key: "query", fieldName: "\(fieldName).query"),
        fieldName: "\(fieldName).query"
      ),
      languageCode: try optionalString(options, key: "languageCode", fieldName: "\(fieldName).languageCode"),
      retrievalDepth: try optionalNumber(options, key: "retrievalDepth", fieldName: "\(fieldName).retrievalDepth"),
      sort: sort,
      offset: try optionalNumber(options, key: "offset", fieldName: "\(fieldName).offset"),
      limit: try optionalNumber(options, key: "limit", fieldName: "\(fieldName).limit"),
      addFields: addFields
    )
  }

  private static func parseDefineStage(
    _ options: [String: Any],
    fieldName: String
  ) throws -> RNFBFirestoreParsedDefineStage {
    RNFBFirestoreParsedDefineStage(
      variables: try parseSelectableNodes(
        requireArray(options, key: "variables", fieldName: "\(fieldName).variables"),
        fieldName: "\(fieldName).variables"
      )
    )
  }

  private static func parseSampleStage(
    _ options: [String: Any],
    fieldName: String
  ) throws -> RNFBFirestoreParsedSampleStage {
    let documents = options["documents"]
    let percentage = options["percentage"]

    if documents == nil && percentage == nil {
      throw PipelineValidationError("pipelineExecute() expected sample stage to include documents or percentage.")
    }

    return RNFBFirestoreParsedSampleStage(
      documents: try optionalNumber(options, key: "documents", fieldName: "\(fieldName).documents"),
      percentage: try optionalNumber(options, key: "percentage", fieldName: "\(fieldName).percentage")
    )
  }

  private static func parseSelectableNodes(
    _ values: [Any],
    fieldName: String,
    requireNonEmpty: Bool = true
  ) throws -> [RNFBFirestoreParsedSelectableNode] {
    if requireNonEmpty && values.isEmpty {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to contain at least one value.")
    }

    return try values.enumerated().map { index, value in
      try parseSelectableNode(value, fieldName: "\(fieldName)[\(index)]")
    }
  }

  private static func parseSelectableNode(
    _ value: Any,
    fieldName: String
  ) throws -> RNFBFirestoreParsedSelectableNode {
    if value is String {
      return RNFBFirestoreParsedSelectableNode(
        expression: try parseExpressionNode(value, fieldName: fieldName),
        alias: nil,
        isFlatFieldAlias: false
      )
    }

    guard let map = value as? [String: Any] else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be a selectable expression.")
    }

    let alias = firstString(map["alias"], map["as"], map["name"])
    if let alias, !alias.isEmpty {
      if map["path"] != nil || map["fieldPath"] != nil || map["segments"] != nil {
        return RNFBFirestoreParsedSelectableNode(
          expression: .field(path: try coerceFieldPath(value, fieldName: "\(fieldName).path")),
          alias: alias,
          isFlatFieldAlias: true
        )
      }

      let expressionValue = firstNonNil(map["expr"], map["expression"], map["field"]) ?? value
      return RNFBFirestoreParsedSelectableNode(
        expression: try parseExpressionNode(expressionValue, fieldName: "\(fieldName).expr"),
        alias: alias,
        isFlatFieldAlias: false
      )
    }

    return RNFBFirestoreParsedSelectableNode(
      expression: try parseExpressionNode(value, fieldName: fieldName),
      alias: nil,
      isFlatFieldAlias: false
    )
  }

  private static func parseOrderingNodes(
    _ values: [Any],
    fieldName: String
  ) throws -> [RNFBFirestoreParsedOrderingNode] {
    guard !values.isEmpty else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to contain at least one value.")
    }

    return try values.enumerated().map { index, value in
      try parseOrderingNode(value, fieldName: "\(fieldName)[\(index)]")
    }
  }

  private static func parseOrderingNode(
    _ value: Any,
    fieldName: String
  ) throws -> RNFBFirestoreParsedOrderingNode {
    if value is String {
      return RNFBFirestoreParsedOrderingNode(
        expression: try parseExpressionNode(value, fieldName: fieldName),
        descending: false,
        fieldShortcut: true
      )
    }

    guard let map = value as? [String: Any] else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be a string or object.")
    }

    let direction = (map["direction"] as? String) ?? "asc"
    let expressionValue: Any
    if (map["__kind"] as? String) == "ordering", let expr = map["expr"] {
      expressionValue = expr
    } else {
      expressionValue = firstNonNil(
        map["expression"],
        map["expr"],
        map["field"],
        map["fieldPath"],
        map["path"],
        value
      ) as Any
    }

    return RNFBFirestoreParsedOrderingNode(
      expression: try parseExpressionNode(expressionValue, fieldName: fieldName),
      descending: isDescendingDirection(direction),
      fieldShortcut: false
    )
  }

  private static func parseAggregateNodes(
    _ values: [Any],
    fieldName: String
  ) throws -> [RNFBFirestoreParsedAggregateNode] {
    guard !values.isEmpty else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to contain at least one value.")
    }

    return try values.enumerated().map { index, value in
      try parseAggregateNode(value, fieldName: "\(fieldName)[\(index)]")
    }
  }

  private static func parseAggregateNode(
    _ value: Any,
    fieldName: String
  ) throws -> RNFBFirestoreParsedAggregateNode {
    guard let map = value as? [String: Any] else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be an object.")
    }

    let aggregateValue = map["aggregate"] ?? value
    guard let aggregateMap = aggregateValue as? [String: Any] else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName).aggregate to be an object.")
    }

    guard let kind = firstString(
      aggregateMap["kind"],
      aggregateMap["name"],
      aggregateMap["function"],
      aggregateMap["op"]
    ), !kind.isEmpty else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to include an aggregate kind.")
    }

    let alias = firstString(map["alias"], map["as"], map["name"]) ?? kind.lowercased()
    let primaryExpression = firstNonNil(aggregateMap["expr"], aggregateMap["field"]) ?? aggregateMap["value"]
    let primaryValue = try primaryExpression.map {
      try parseValueNode($0, fieldName: "\(fieldName).expr")
    }
    let args = try parseArgumentValueNodes(aggregateMap["args"], fieldName: "\(fieldName).args")

    return RNFBFirestoreParsedAggregateNode(kind: kind, alias: alias, primaryValue: primaryValue, args: args)
  }

  private static func parseExpressionNode(
    _ value: Any,
    fieldName: String
  ) throws -> RNFBFirestoreParsedExpressionNode {
    let rootBox = ParsedExpressionNodeBox()
    try parseExpressionValueTree(.expressionEnter(value, rootBox, fieldName))

    guard let expression = rootBox.value else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be provided.")
    }

    return expression
  }

  private static func parseArgumentValueNodes(
    _ argsValue: Any?,
    fieldName: String
  ) throws -> [RNFBFirestoreParsedValueNode] {
    guard let argsValue else {
      return []
    }

    if let rawArgs = argsValue as? [Any] {
      return try rawArgs.enumerated().map { index, value in
        try parseValueNode(value, fieldName: "\(fieldName)[\(index)]")
      }
    }

    return [try parseValueNode(argsValue, fieldName: "\(fieldName)[0]")]
  }

  private static func parseValueNode(
    _ value: Any,
    fieldName: String
  ) throws -> RNFBFirestoreParsedValueNode {
    let rootBox = ParsedValueNodeBox()
    try parseExpressionValueTree(.valueEnter(value, rootBox, fieldName))

    guard let parsedValue = rootBox.value else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be provided.")
    }

    return parsedValue
  }

  private static func parseQuerySourceValueNode(
    _ value: Any,
    fieldName: String
  ) throws -> RNFBFirestoreParsedValueNode {
    let rootBox = ParsedValueNodeBox()
    var stack: [QuerySourceValueParseFrame] = [
      .enter(value, rootBox),
    ]

    while let frame = stack.popLast() {
      switch frame {
      case let .enter(value, box):
        if let map = value as? [String: Any] {
          let entries = map.map { (key: $0.key, value: $0.value, box: ParsedValueNodeBox()) }
          stack.append(.exitMap(box, entries.map { ($0.key, $0.box) }))
          for entry in entries.reversed() {
            stack.append(.enter(entry.value, entry.box))
          }
          continue
        }

        if let list = value as? [Any] {
          let childBoxes = list.map { _ in ParsedValueNodeBox() }
          stack.append(.exitList(box, childBoxes))
          for index in list.indices.reversed() {
            stack.append(.enter(list[index], childBoxes[index]))
          }
          continue
        }

        box.value = .primitive(value)
      case let .exitList(box, childBoxes):
        box.value = .list(try childBoxes.enumerated().map { index, childBox in
          guard let value = childBox.value else {
            throw PipelineValidationError("pipelineExecute() expected \(fieldName)[\(index)] to be provided.")
          }
          return value
        })
      case let .exitMap(box, entries):
        box.value = .map(try entries.reduce(into: [String: RNFBFirestoreParsedValueNode]()) { result, entry in
          guard let value = entry.1.value else {
            throw PipelineValidationError("pipelineExecute() expected \(fieldName).\(entry.0) to be provided.")
          }
          result[entry.0] = value
        })
      }
    }

    guard let parsedValue = rootBox.value else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be provided.")
    }

    return parsedValue
  }

  private static func isExpressionLike(_ map: [String: Any]) -> Bool {
    if isSerializedReferencePathConstantMap(map) {
      return false
    }
    if let exprType = map["exprType"] as? String, exprType.lowercased() == "pipelinevalue" {
      return false
    }
    return map["exprType"] != nil || map["operator"] != nil || map["name"] != nil || map["expr"] != nil ||
      map["expression"] != nil || map["fieldPath"] != nil || map["path"] != nil ||
      map["segments"] != nil || map["_segments"] != nil
  }

  private static let minTimestampSeconds: Int64 = -62_135_596_800
  private static let maxTimestampSeconds: Int64 = 253_402_300_799
  private static let maxTimestampNanoseconds: Int64 = 999_999_999

  // JS sends Timestamp and Date constants as { __kind: "timestamp", seconds, nanoseconds }.
  // Range is checked here because Timestamp(seconds:nanoseconds:) raises an uncatchable exception.
  static func serializedTimestamp(_ map: [String: Any], fieldName: String) throws -> Timestamp? {
    guard map["__kind"] as? String == "timestamp" else {
      return nil
    }
    guard let seconds = wholeNumber(map["seconds"], min: minTimestampSeconds, max: maxTimestampSeconds),
          let nanoseconds = wholeNumber(map["nanoseconds"], min: 0, max: maxTimestampNanoseconds) else {
      throw PipelineValidationError(
        "pipelineExecute() expected \(fieldName) to be a timestamp with integer seconds between " +
          "\(minTimestampSeconds) and \(maxTimestampSeconds) and integer nanoseconds between 0 and " +
          "\(maxTimestampNanoseconds).")
    }
    return Timestamp(seconds: seconds, nanoseconds: Int32(nanoseconds))
  }

  // JS sends Bytes constants as { __kind: "bytes", base64 }.
  static func serializedBytes(_ map: [String: Any], fieldName: String) throws -> Data? {
    guard map["__kind"] as? String == "bytes" else {
      return nil
    }
    guard let base64 = map["base64"] as? String, let data = Data(base64Encoded: base64) else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be bytes with a base64 string.")
    }
    return data
  }

  // JS sends VectorValue constants as { __kind: "vector", values }.
  static func serializedVector(_ map: [String: Any], fieldName: String) throws -> VectorValue? {
    guard map["__kind"] as? String == "vector" else {
      return nil
    }
    guard let values = map["values"] as? [Any] else {
      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be a vector of finite numbers.")
    }
    var numbers: [NSNumber] = []
    numbers.reserveCapacity(values.count)
    for value in values {
      guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
            number.doubleValue.isFinite else {
        throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be a vector of finite numbers.")
      }
      numbers.append(NSNumber(value: number.doubleValue))
    }
    return VectorValue(__array: numbers)
  }

  // JS sends GeoPoint constants as { __kind: "geoPoint", latitude, longitude }.
  // Range is checked here because GeoPoint(latitude:longitude:) raises an uncatchable exception.
  static func serializedGeoPoint(_ map: [String: Any], fieldName: String) throws -> GeoPoint? {
    guard map["__kind"] as? String == "geoPoint" else {
      return nil
    }
    guard let latitude = finiteNumber(map["latitude"], min: -90, max: 90),
          let longitude = finiteNumber(map["longitude"], min: -180, max: 180) else {
      throw PipelineValidationError(
        "pipelineExecute() expected \(fieldName) to be a geo point with latitude between -90 and 90 " +
          "and longitude between -180 and 180.")
    }
    return GeoPoint(latitude: latitude, longitude: longitude)
  }

  // Timestamp, Bytes, VectorValue or GeoPoint for a tagged map, nil for any other map.
  static func serializedTaggedValue(_ map: [String: Any], fieldName: String) throws -> Any? {
    if let timestamp = try serializedTimestamp(map, fieldName: fieldName) {
      return timestamp
    }
    if let bytes = try serializedBytes(map, fieldName: fieldName) {
      return bytes
    }
    if let vector = try serializedVector(map, fieldName: fieldName) {
      return vector
    }
    return try serializedGeoPoint(map, fieldName: fieldName)
  }

  private static func finiteNumber(_ value: Any?, min: Double, max: Double) -> Double? {
    guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else {
      return nil
    }
    let double = number.doubleValue
    guard double.isFinite, double >= min, double <= max else {
      return nil
    }
    return double
  }

  private static func wholeNumber(_ value: Any?, min: Int64, max: Int64) -> Int64? {
    guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else {
      return nil
    }
    let doubleValue = number.doubleValue
    guard doubleValue.isFinite, doubleValue.rounded() == doubleValue,
          doubleValue >= Double(min), doubleValue <= Double(max) else {
      return nil
    }
    return Int64(doubleValue)
  }

  private final class RevivedValueBox {
    var value: Any = NSNull()
  }

  private enum ReviveTimestampFrame {
    case enter(Any, String, RevivedValueBox)
    case listExit(RevivedValueBox, [RevivedValueBox])
    case mapExit(RevivedValueBox, [(String, RevivedValueBox)])
  }

  // Values that skip the expression parser (rawStage params/options) still carry tagged values.
  static func reviveSerializedTaggedValues(_ value: Any, fieldName: String) throws -> Any {
    let rootBox = RevivedValueBox()
    var stack: [ReviveTimestampFrame] = [.enter(value, fieldName, rootBox)]

    while let frame = stack.popLast() {
      switch frame {
      case let .enter(value, currentFieldName, box):
        if let map = value as? [String: Any] {
          if let taggedValue = try serializedTaggedValue(map, fieldName: currentFieldName) {
            box.value = taggedValue
            continue
          }
          let entries = map.map { (key: $0.key, value: $0.value, box: RevivedValueBox()) }
          stack.append(.mapExit(box, entries.map { ($0.key, $0.box) }))
          for entry in entries {
            stack.append(.enter(entry.value, "\(currentFieldName).\(entry.key)", entry.box))
          }
          continue
        }
        if let list = value as? [Any] {
          let childBoxes = list.map { _ in RevivedValueBox() }
          stack.append(.listExit(box, childBoxes))
          for index in list.indices {
            stack.append(.enter(list[index], "\(currentFieldName)[\(index)]", childBoxes[index]))
          }
          continue
        }
        box.value = value
      case let .listExit(box, childBoxes):
        box.value = childBoxes.map { $0.value }
      case let .mapExit(box, entries):
        var output: [String: Any] = [:]
        for (key, childBox) in entries {
          output[key] = childBox.value
        }
        box.value = output
      }
    }

    return rootBox.value
  }

  private static func isSerializedReferencePathConstantMap(_ map: [String: Any]) -> Bool {
    guard let path = map["path"] as? String, path.contains("/") else {
      return false
    }

    for key in map.keys {
      switch key {
      case "path", "firestore", "alias", "as", "__kind":
        continue
      default:
        return false
      }
    }

    return true
  }

  private static func coerceFieldPath(
    _ value: Any,
    fieldName: String
  ) throws -> String {
    var currentValue: Any = value

    while true {
      if let fieldPath = currentValue as? String, !fieldPath.isEmpty {
        return fieldPath
      }

      if let map = currentValue as? [String: Any] {
        let path = firstNonNil(map["path"], map["fieldPath"])
        if let path, !(path is [String: Any]) {
          currentValue = path
          continue
        }

        let segments = (map["segments"] as? [Any]) ?? (map["_segments"] as? [Any])
        if let segments {
          let stringSegments = try segments.enumerated().map { _, segment -> String in
            guard let stringSegment = segment as? String else {
              throw PipelineValidationError("pipelineExecute() expected \(fieldName) segment values to be strings.")
            }
            return stringSegment
          }

          let pathValue = stringSegments.joined(separator: ".")
          if !pathValue.isEmpty {
            return pathValue
          }
        }
      }

      throw PipelineValidationError("pipelineExecute() expected \(fieldName) to resolve to a field path string.")
    }
  }

  private static func parseExpressionValueTree(
    _ initialFrame: ExpressionValueParseFrame
  ) throws {
    var stack: [ExpressionValueParseFrame] = [initialFrame]

    while let frame = stack.popLast() {
      switch frame {
      case let .expressionEnter(value, box, fieldName):
        if let stringValue = value as? String {
          box.value = .field(path: stringValue)
          continue
        }

        if let map = value as? [String: Any] {
          if let nested = map["expr"] {
            stack.append(.expressionEnter(nested, box, "\(fieldName).expr"))
            continue
          }
          if let nested = map["expression"] {
            stack.append(.expressionEnter(nested, box, "\(fieldName).expression"))
            continue
          }

          if let operatorName = map["operator"] as? String {
            let normalizedOperator = operatorName.uppercased()
            if normalizedOperator == "AND" || normalizedOperator == "OR" {
              guard let queries = map["queries"] as? [Any], !queries.isEmpty else {
                throw PipelineValidationError("pipelineExecute() expected \(fieldName).queries to contain boolean expressions.")
              }

              let queryBoxes = queries.map { _ in ParsedExpressionNodeBox() }
              stack.append(.expressionOperatorLogicalExit(box, normalizedOperator, queryBoxes, fieldName))
              for index in queries.indices.reversed() {
                stack.append(.expressionEnter(queries[index], queryBoxes[index], "\(fieldName).queries[\(index)]"))
              }
              continue
            }

            let fieldValue = map["fieldPath"] ?? map["field"]
            guard let fieldValue else {
              throw PipelineValidationError("pipelineExecute() expected \(fieldName).fieldPath to be provided.")
            }

            let rightValue = map["value"] ?? map["right"] ?? map["operand"] ?? NSNull()
            let fieldBox = ParsedExpressionNodeBox()
            let valueBox = ParsedValueNodeBox()
            stack.append(.expressionOperatorBinaryExit(box, normalizedOperator, fieldBox, valueBox, fieldName))
            stack.append(.valueEnter(rightValue, valueBox, "\(fieldName).value"))
            stack.append(.expressionEnter(fieldValue, fieldBox, "\(fieldName).fieldPath"))
            continue
          }

          if let exprType = map["exprType"] as? String {
            let normalizedType = exprType.lowercased()
            if normalizedType == "field" {
              box.value = .field(path: try coerceFieldPath(value, fieldName: fieldName))
              continue
            }
            if normalizedType == "constant" {
              let valueBox = ParsedValueNodeBox()
              var constantValue = map["value"] as Any
              if map["integerLiteral"] as? Bool == true {
                constantValue = coerceIntegerLiteralConstantValue(constantValue)
              }
              stack.append(.expressionConstantExit(box, valueBox, fieldName))
              stack.append(.valueEnter(constantValue, valueBox, "\(fieldName).value"))
              continue
            }
            if normalizedType == "variable" {
              guard let name = map["name"] as? String, !name.isEmpty else {
                throw PipelineValidationError("pipelineExecute() expected \(fieldName).name to be a non-empty string.")
              }
              box.value = .variable(name: name)
              continue
            }
          }

          if map["name"] != nil {
            guard let nameValue = map["name"] as? String, !nameValue.isEmpty else {
              throw PipelineValidationError("pipelineExecute() expected \(fieldName).name to be a non-empty string.")
            }

            let rawArgs: [Any]
            if let args = map["args"] as? [Any] {
              rawArgs = args
            } else if let singleArg = map["args"] {
              rawArgs = [singleArg]
            } else {
              rawArgs = []
            }

            let argBoxes = rawArgs.map { _ in ParsedValueNodeBox() }
            stack.append(.expressionFunctionExit(box, nameValue, argBoxes, fieldName))
            for index in rawArgs.indices.reversed() {
              stack.append(.valueEnter(rawArgs[index], argBoxes[index], "\(fieldName).args[\(index)]"))
            }
            continue
          }

          if isSerializedReferencePathConstantMap(map) {
            let path = try coerceFieldPath(value, fieldName: fieldName)
            box.value = .constant(.primitive(path))
            continue
          }

          if map["fieldPath"] != nil || map["path"] != nil || map["segments"] != nil || map["_segments"] != nil {
            box.value = .field(path: try coerceFieldPath(value, fieldName: fieldName))
            continue
          }
        }

        let valueBox = ParsedValueNodeBox()
        stack.append(.expressionConstantExit(box, valueBox, fieldName))
        stack.append(.valueEnter(value, valueBox, fieldName))
      case let .expressionValueExit(box, expressionBox, fieldName):
        guard let expression = expressionBox.value else {
          throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be provided.")
        }
        box.value = .expression(expression)
      case let .expressionConstantExit(box, valueBox, fieldName):
        guard let value = valueBox.value else {
          throw PipelineValidationError("pipelineExecute() expected \(fieldName) to be provided.")
        }
        box.value = .constant(value)
      case let .expressionFunctionExit(box, name, argBoxes, fieldName):
        let args = try argBoxes.enumerated().map { index, argBox in
          guard let value = argBox.value else {
            throw PipelineValidationError("pipelineExecute() expected \(fieldName).args[\(index)] to be provided.")
          }
          return value
        }
        box.value = .function(name: name, args: args)
      case let .expressionOperatorLogicalExit(box, normalizedOperator, queryBoxes, fieldName):
        let args = try queryBoxes.enumerated().map { index, queryBox in
          guard let expression = queryBox.value else {
            throw PipelineValidationError("pipelineExecute() expected \(fieldName).queries[\(index)] to be provided.")
          }
          return RNFBFirestoreParsedValueNode.expression(expression)
        }
        box.value = .function(name: normalizedOperator == "AND" ? "and" : "or", args: args)
      case let .expressionOperatorBinaryExit(box, normalizedOperator, fieldBox, valueBox, fieldName):
        guard let fieldExpression = fieldBox.value else {
          throw PipelineValidationError("pipelineExecute() expected \(fieldName).fieldPath to be provided.")
        }
        guard let rightValue = valueBox.value else {
          throw PipelineValidationError("pipelineExecute() expected \(fieldName).value to be provided.")
        }
        box.value = .function(name: mapOperatorToFunction(normalizedOperator), args: [
          .expression(fieldExpression),
          rightValue,
        ])
      case let .valueEnter(value, box, fieldName):
        if let map = value as? [String: Any] {
          // A PipelineValue is an opaque nested-pipeline subquery (scalar/array).
          // Preserve the raw map verbatim so the node builder can re-parse the
          // nested pipeline via parsePipelineMap. Descending into it here would
          // treat the nested pipeline's stages (e.g. AggregateFunction nodes)
          // as outer expressions and loop forever.
          if let exprType = map["exprType"] as? String, exprType.lowercased() == "pipelinevalue" {
            box.value = .primitive(value)
            continue
          }

          if let taggedValue = try serializedTaggedValue(map, fieldName: fieldName) {
            box.value = .primitive(taggedValue)
            continue
          }

          if isExpressionLike(map) {
            let expressionBox = ParsedExpressionNodeBox()
            stack.append(.expressionValueExit(box, expressionBox, fieldName))
            stack.append(.expressionEnter(value, expressionBox, fieldName))
            continue
          }

          let entries = map.map { (key: $0.key, value: $0.value, box: ParsedValueNodeBox()) }
          stack.append(.valueMapExit(box, entries.map { ($0.key, $0.box) }, fieldName))
          for entry in entries.reversed() {
            stack.append(.valueEnter(entry.value, entry.box, "\(fieldName).\(entry.key)"))
          }
          continue
        }

        if let list = value as? [Any] {
          let childBoxes = list.map { _ in ParsedValueNodeBox() }
          stack.append(.valueListExit(box, childBoxes, fieldName))
          for index in list.indices.reversed() {
            stack.append(.valueEnter(list[index], childBoxes[index], "\(fieldName)[\(index)]"))
          }
          continue
        }

        box.value = .primitive(value)
      case let .valueListExit(box, childBoxes, fieldName):
        box.value = .list(try childBoxes.enumerated().map { index, childBox in
          guard let value = childBox.value else {
            throw PipelineValidationError("pipelineExecute() expected \(fieldName)[\(index)] to be provided.")
          }
          return value
        })
      case let .valueMapExit(box, entries, fieldName):
        box.value = .map(try entries.reduce(into: [String: RNFBFirestoreParsedValueNode]()) { result, entry in
          guard let value = entry.1.value else {
            throw PipelineValidationError("pipelineExecute() expected \(fieldName).\(entry.0) to be provided.")
          }
          result[entry.0] = value
        })
      }
    }
  }

  private static func firstString(_ values: Any?...) -> String? {
    for value in values {
      if let stringValue = value as? String, !stringValue.isEmpty {
        return stringValue
      }
    }

    return nil
  }

  private static func firstNonNil(_ values: Any?...) -> Any? {
    for value in values where value != nil {
      return value
    }

    return nil
  }

  private static func isDescendingDirection(_ direction: String?) -> Bool {
    guard let direction else {
      return false
    }

    let normalized = direction.lowercased()
    return normalized == "desc" || normalized == "descending"
  }


  private static func coerceIntegerLiteralConstantValue(_ value: Any) -> Any {
    if let boolValue = value as? Bool {
      return boolValue ? 1 : 0
    }
    if let number = value as? NSNumber {
      if CFGetTypeID(number) == CFBooleanGetTypeID() {
        return number.boolValue ? 1 : 0
      }
      let doubleValue = number.doubleValue
      if doubleValue.isFinite,
         doubleValue.rounded() == doubleValue,
         doubleValue >= Double(Int.min),
         doubleValue <= Double(Int.max) {
        return number.intValue
      }
    }
    if let intValue = value as? Int {
      return intValue
    }
    return value
  }

  private static func mapOperatorToFunction(_ operatorName: String) -> String {
    switch operatorName {
    case "==", "=", "EQUAL": return "equal"
    case "!=", "<>", "NOT_EQUAL": return "not_equal"
    case ">", "GREATER_THAN": return "greater_than"
    case ">=", "GREATER_THAN_OR_EQUAL": return "greater_than_or_equal"
    case "<", "LESS_THAN": return "less_than"
    case "<=", "LESS_THAN_OR_EQUAL": return "less_than_or_equal"
    case "ARRAY_CONTAINS", "ARRAY-CONTAINS": return "array_contains"
    case "ARRAY_CONTAINS_ANY", "ARRAY-CONTAINS-ANY": return "array_contains_any"
    case "ARRAY_CONTAINS_ALL", "ARRAY-CONTAINS-ALL": return "array_contains_all"
    case "IN": return "equal_any"
    case "NOT_IN": return "not_equal_any"
    default: return operatorName.lowercased()
    }
  }
}
