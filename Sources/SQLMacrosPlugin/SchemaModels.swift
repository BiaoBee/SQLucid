//
//  SchemaModels.swift
//  SQL
//
//  Created by Biao Luo on 23/04/2026.
//

import SwiftSyntax

struct SchemaOptions {
  var name: String?
  var primaryKey: [String] = []
  var ifNotExists = false
}

struct StoredColumn {
  let propertyName: String
  let columnName: String
  /// The Swift type of the column, without any optional wrapper.
  let type: String
  /// An optional property makes a nullable column.
  let isOptional: Bool
  let isUnique: Bool
  let isPrimaryKey: Bool
  let defaultExpression: String?
  let sourceNode: Syntax
}

struct AttributeFlags {
  var included = false
  var explicitName: String?
  var isUnique = false
  var isPrimaryKey = false
  var defaultExpression: String?
  var sourceNode: Syntax?
}
