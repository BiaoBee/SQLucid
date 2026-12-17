//
//  TableSchema.swift
//  SQLucid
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
  var isAutoIncrement: Bool { get }
  var defaultSQLValue: SQLValue? { get }
  /// The column this one references, if it is a foreign key.
  var foreignKey: ForeignKey? { get }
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
  public private(set) var isUnique: Bool
  public private(set) var isAutoIncrement = false
  public private(set) var defaultValue: T?
  public internal(set) var foreignKey: ForeignKey?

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
    var column = self
    column.isUnique = isUnique
    return column
  }

  /// The value of a row inserted without this column. It is evaluated now and written into the
  /// table, so `.default(Date())` gives every row this moment, not the time of its insert.
  public func `default`(_ value: T) -> Column {
    var column = self
    column.defaultValue = value
    return column
  }
}

extension Column where T: SQLInteger {
  /// Never gives a new row the id of a deleted one. The column must be the table's only primary key.
  public func autoIncrement() -> Column {
    var column = self
    column.isAutoIncrement = true
    return column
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

  /// An index on one or more columns of a hand-written table, such as
  /// `users.index(name: "users_email", columns: email)`. It takes at least one column, so an index
  /// without columns can't be written. A column of another table or alias stops. A `@Schema` type
  /// has `User.index(name:columns:)`, which takes `.email` and checks the table at compile time.
  public func index(
    name: String,
    columns first: any ColumnRepresentable,
    _ rest: any ColumnRepresentable...,
    isUnique: Bool = false,
    ifNotExists: Bool = false
  ) -> IndexDefinition {
    index(name: name, columns: [first] + rest, isUnique: isUnique, ifNotExists: ifNotExists)
  }

  func index(
    name: String, columns: [any ColumnRepresentable], isUnique: Bool, ifNotExists: Bool
  ) -> IndexDefinition {
    for column in columns {
      if let other = column.table {
        precondition(
          other.lowercased() == self.name.lowercased(),
          "CREATE INDEX on '\(self.name)' names '\(other).\(column.name)', a column of another table or alias"
        )
      }
    }

    return IndexDefinition(
      name: name,
      tableName: self.name,
      columns: columns.map(\.name),
      isUnique: isUnique,
      ifNotExists: ifNotExists
    )
  }

  /// Renames the table, with `ALTER TABLE … RENAME TO`.
  ///
  /// - Warning: Run `PRAGMA legacy_alter_table = OFF` on the connection first. Apple's SQLite has it
  ///   on, which leaves views, and the bodies of triggers, on the old name. With foreign keys off,
  ///   SQLite's default, it leaves the references of foreign keys on the old name too.
  ///   `PRAGMA foreign_keys = ON` fixes only the references.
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

  /// Adds a nullable column, such as `Column<String?>(name: "bio")`. Existing rows get its
  /// default, or `NULL` without one.
  public func addColumn<Wrapped>(_ column: Column<Wrapped?>) -> AlterTableStatement {
    AlterTableStatement(tableName: name, operation: .addColumn(column))
  }

  @available(
    *, unavailable,
    message:
      "a NOT NULL column needs a value for the existing rows: pass it as default:, or make the column optional"
  )
  public func addColumn<T>(_ column: Column<T>) -> AlterTableStatement {
    fatalError()
  }

  /// Adds a `NOT NULL` column. SQLite needs a value for the existing rows, so it takes one as
  /// `default:`, which replaces any default the column already has:
  /// `addColumn(Column<Int>(name: "score"), default: 0)`.
  public func addColumn<T>(_ column: Column<T>, default value: T) -> AlterTableStatement {
    AlterTableStatement(tableName: name, operation: .addColumn(column.default(value)))
  }
}

extension SQLWritableTable {
  /// An index on one or more columns of the table, each written with a leading dot:
  ///
  /// ```swift
  /// User.index(name: "users_email", columns: .email, isUnique: true)
  /// User.index(name: "users_name_age", columns: .name, .age)
  /// ```
  ///
  /// It takes at least one column, and only columns of this table.
  public static func index(
    name: String,
    columns first: Columns,
    _ rest: Columns...,
    isUnique: Bool = false,
    ifNotExists: Bool = false
  ) -> IndexDefinition {
    schema.index(
      name: name, columns: ([first] + rest).map(\._column), isUnique: isUnique,
      ifNotExists: ifNotExists)
  }
}
