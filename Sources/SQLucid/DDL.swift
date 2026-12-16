//
//  DDL.swift
//  SQLucid
//
//  Created by Biao Luo on 19/04/2026.
//

import Foundation

/// An index, for `CREATE INDEX`. `TableSchema.index(name:columns:)` makes one for a table, with
/// at least one column.
public struct IndexDefinition: Sendable {
  let name: String
  let tableName: String
  let columns: [String]
  let isUnique: Bool
  let ifNotExists: Bool

  init(
    name: String,
    tableName: String,
    columns: [String],
    isUnique: Bool = false,
    ifNotExists: Bool = false
  ) {
    self.name = name
    self.tableName = tableName
    self.columns = columns
    self.isUnique = isUnique
    self.ifNotExists = ifNotExists
  }
}

/// What an `ALTER TABLE` statement changes.
enum AlterTableOperation: Sendable {
  case renameTable(to: String)
  case renameColumn(from: String, to: String)
  case addColumn(any ColumnRepresentable)
}

/// An `ALTER TABLE` statement, made by `rename(to:)`, `renameColumn(_:to:)` or `addColumn(_:)` on
/// a `TableSchema`.
public struct AlterTableStatement: Sendable {
  let tableName: String
  let operation: AlterTableOperation

  init(tableName: String, operation: AlterTableOperation) {
    self.tableName = tableName
    self.operation = operation
  }
}

/// A schema statement to render with `SQLRenderer.render(_:)`, such as
/// `.createTable(User.schema)` or `.dropTable(name: "users", ifExists: true)`.
public enum DDLStatement: Sendable {
  case createTable(TableSchema)
  case dropTable(name: String, ifExists: Bool)
  case createIndex(IndexDefinition)
  case dropIndex(name: String, ifExists: Bool)
  case alterTable(AlterTableStatement)
}
