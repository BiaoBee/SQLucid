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
  let type: String
  let wrappedType: String
  let isOptional: Bool
  let isNullable: Bool
  let isUnique: Bool
  let isPrimaryKey: Bool
  let defaultExpression: String?
}

struct AttributeFlags {
  var included = false
  var explicitName: String?
  var isNullable = false
  var isUnique = false
  var isPrimaryKey = false
  var defaultExpression: String?
  var sourceNode: Syntax?
}
