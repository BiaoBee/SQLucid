//
//  SchemaModels.swift
//  SQLucid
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
  let isAutoIncrement: Bool
  let defaultExpression: String?
  /// The call that makes the column a foreign key, such as `.references(User.id)`.
  let referencesCall: String?
  let sourceNode: Syntax
}

struct AttributeFlags {
  var included = false
  var explicitName: String?
  var isUnique = false
  var isPrimaryKey = false
  var isAutoIncrement = false
  var defaultExpression: String?
  var foreignKey = ForeignKeyOptions()
  var sourceNode: Syntax?
}

/// The foreign key arguments of `@Column`, as written.
struct ForeignKeyOptions {
  var table: String?
  var column: String?
  var onDelete: String?
  var onUpdate: String?
}
