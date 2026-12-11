//
//  TableSchema.swift
//  SQL
//
//  Created by Biao Luo on 19/04/2026.
//

import Foundation

/// A column with its type erased, as a table's list of columns holds it.
public protocol ColumnRepresentable: Selectable {
  var name: String { get }
  /// The table name or alias that qualifies the column in queries, such as `users` in
  /// `"users"."id"`. A column without one renders unqualified.
  var table: String? { get }
  var sqlType: SQLType { get }
  var isNullable: Bool { get }
  var isUnique: Bool { get }
  var defaultSQLValue: SQLValue? { get }
}

extension ColumnRepresentable {
  public var sqlExpression: AnySQLExpression {
    if let table {
      return AnySQLExpression(.qualifiedColumn(ColumnReference(table: table, name: name)))
    }

    return AnySQLExpression(.column(name))
  }
}

/// A column whose values have the Swift type `T`. `@Schema` generates one per property, such as
/// `User.name`, a `Column<String>` qualified by its table. An optional `T` makes it nullable.
/// Written by hand, `Column<Int>(name: "id", table: "users")`, it is qualified only with `table:`.
public struct Column<T: SQLRepresentable & Sendable>: ColumnRepresentable, SQLOperand {
  public typealias Value = T

  public let name: String
  public let table: String?
  public let sqlType: SQLType = T.sqlType
  public let isUnique: Bool
  public let defaultValue: T?

  /// True when `T` is optional, such as `Column<String?>`. The type is the only source of
  /// nullability, so `Column<String>` is `NOT NULL`.
  public var isNullable: Bool {
    T.self is any OptionalType.Type
  }

  public var defaultSQLValue: SQLValue? {
    defaultValue.map(T.sqlValue)
  }

  public init(
    name: String,
    table: String? = nil,
    isUnique: Bool = false,
    defaultValue: T? = nil
  ) {
    self.name = name
    self.table = table
    self.isUnique = isUnique
    self.defaultValue = defaultValue
  }

  public func unique(_ isUnique: Bool = true) -> Column {
    Column(
      name: name,
      table: table,
      isUnique: isUnique,
      defaultValue: defaultValue
    )
  }

  public func `default`(_ value: T) -> Column {
    Column(
      name: name,
      table: table,
      isUnique: isUnique,
      defaultValue: value
    )
  }

}

/// A table: its name, columns and primary key. `@Schema` generates one as `User.schema`, and it
/// renders `CREATE TABLE`, indexes and `ALTER TABLE`.
public struct TableSchema: Sendable {
  let name: String
  let columns: [any ColumnRepresentable]
  let primaryKey: [String]
  let ifNotExists: Bool

  public init(
    name: String,
    columns: [any ColumnRepresentable],
    primaryKey: [String] = [],
    ifNotExists: Bool = false
  ) {
    self.name = name
    self.columns = columns
    self.primaryKey = primaryKey
    self.ifNotExists = ifNotExists
  }
}

struct TableSource: Sendable {
  let schema: TableSchema
  let alias: String?

  init(schema: TableSchema, alias: String? = nil) {
    self.schema = schema
    self.alias = alias
  }

  func aliased(_ alias: String) -> TableSource {
    TableSource(schema: schema, alias: alias)
  }

  func select(_ items: [any Selectable] = []) -> Query {
    Query(from: self).selecting(items)
  }
}

extension TableSchema {
  func aliased(_ alias: String) -> TableSource {
    TableSource(schema: self, alias: alias)
  }

  public func index(
    name: String,
    columns: [String],
    isUnique: Bool = false,
    ifNotExists: Bool = false
  ) -> IndexDefinition {
    IndexDefinition(
      name: name,
      tableName: self.name,
      columns: columns,
      isUnique: isUnique,
      ifNotExists: ifNotExists
    )
  }

  public func rename(to newName: String) -> AlterTableStatement {
    AlterTableStatement(
      tableName: name,
      operation: .renameTable(to: newName)
    )
  }

  public func renameColumn(_ oldName: String, to newName: String) -> AlterTableStatement {
    AlterTableStatement(
      tableName: name,
      operation: .renameColumn(from: oldName, to: newName)
    )
  }

  public func addColumn(_ column: any ColumnRepresentable) -> AlterTableStatement {
    AlterTableStatement(
      tableName: name,
      operation: .addColumn(column)
    )
  }
}
