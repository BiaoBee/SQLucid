//
//  TableSchema.swift
//  SQL
//
//  Created by Biao Luo on 19/04/2026.
//

import Foundation

public protocol ColumnRepresentable: Sendable {
    var name: String { get }
    var tableAlias: String? { get }
    var sqlType: SQLType { get }
    var isNullable: Bool { get }
    var isUnique: Bool { get }
    var defaultSQLValue: SQLValue? { get }
}

public struct Column<T: SQLRepresentable & Sendable>: ColumnRepresentable {
    public let name: String
    public let tableAlias: String?
    public let sqlType: SQLType = T.sqlType
    public let isNullable: Bool
    public let isUnique: Bool
    public let defaultValue: T?

    public var defaultSQLValue: SQLValue? {
        defaultValue.map(T.sqlValue)
    }

    public init(
        name: String,
        tableAlias: String? = nil,
        isNullable: Bool = true,
        isUnique: Bool = false,
        defaultValue: T? = nil
    ) {
        self.name = name
        self.tableAlias = tableAlias
        self.isNullable = isNullable
        self.isUnique = isUnique
        self.defaultValue = defaultValue
    }

    public func nullable(_ isNullable: Bool = true) -> Column {
        Column(
            name: name,
            tableAlias: tableAlias,
            isNullable: isNullable,
            isUnique: isUnique,
            defaultValue: defaultValue
        )
    }

    public func notNull(_ isNotNull: Bool = true) -> Column {
        nullable(!isNotNull)
    }

    public func unique(_ isUnique: Bool = true) -> Column {
        Column(
            name: name,
            tableAlias: tableAlias,
            isNullable: isNullable,
            isUnique: isUnique,
            defaultValue: defaultValue
        )
    }

    public func `default`(_ value: T) -> Column {
        Column(
            name: name,
            tableAlias: tableAlias,
            isNullable: isNullable,
            isUnique: isUnique,
            defaultValue: value
        )
    }

    public func aliased(_ alias: String) -> Column {
        Column(
            name: name,
            tableAlias: alias,
            isNullable: isNullable,
            isUnique: isUnique,
            defaultValue: defaultValue
        )
    }
}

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

public struct TableSource: Sendable {
    let schema: TableSchema
    let alias: String?

    public init(schema: TableSchema, alias: String? = nil) {
        self.schema = schema
        self.alias = alias
    }

    public func column<T: SQLRepresentable & Sendable>(
        _ type: T.Type,
        _ name: String
    ) -> Column<T> {
        Column(name: name, tableAlias: alias)
    }

    public func aliased(_ alias: String) -> TableSource {
        TableSource(schema: schema, alias: alias)
    }

    public func select(_ columns: [any ColumnRepresentable] = []) -> Query {
        Query(from: self, selectedColumns: columns)
    }
}

extension TableSchema {
    public func aliased(_ alias: String) -> TableSource {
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

let userTable = TableSchema(
    name: "users",
    columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "name"),
        Column<Int>(name: "age")
    ],
    primaryKey: ["id"]
)
