//
//  DDL.swift
//  SQL
//
//  Created by Biao Luo on 19/04/2026.
//

import Foundation

public struct IndexDefinition: Sendable {
    let name: String
    let tableName: String
    let columns: [String]
    let isUnique: Bool
    let ifNotExists: Bool

    public init(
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

public enum AlterTableOperation: Sendable {
    case renameTable(to: String)
    case renameColumn(from: String, to: String)
    case addColumn(any ColumnRepresentable)
}

public struct AlterTableStatement: Sendable {
    let tableName: String
    let operation: AlterTableOperation

    public init(tableName: String, operation: AlterTableOperation) {
        self.tableName = tableName
        self.operation = operation
    }
}

public enum DDLStatement: Sendable {
    case createTable(TableSchema)
    case dropTable(name: String, ifExists: Bool)
    case createIndex(IndexDefinition)
    case dropIndex(name: String, ifExists: Bool)
    case alterTable(AlterTableStatement)
}
