//
//  DML.swift
//  SQL
//
//  Created by Biao Luo on 19/04/2026.
//

import Foundation

public enum InsertMode: Sendable, Equatable {
    case insert
    case orReplace
    case orIgnore

    public var sqlPrefix: String {
        switch self {
        case .insert: "INSERT"
        case .orReplace: "INSERT OR REPLACE"
        case .orIgnore: "INSERT OR IGNORE"
        }
    }
}

public enum UpdateMode: Sendable, Equatable {
    case update
    case orReplace
    case orIgnore
    case orAbort
    case orFail
    case orRollback

    public var sqlPrefix: String {
        switch self {
        case .update: "UPDATE"
        case .orReplace: "UPDATE OR REPLACE"
        case .orIgnore: "UPDATE OR IGNORE"
        case .orAbort: "UPDATE OR ABORT"
        case .orFail: "UPDATE OR FAIL"
        case .orRollback: "UPDATE OR ROLLBACK"
        }
    }
}

public struct UpsertClause: Sendable, Equatable {
    let conflictColumns: [String]?
    let action: UpsertAction
}

public enum UpsertAction: Sendable, Equatable {
    case doNothing
    case update(assignments: [UpdateAssignment])
}

public struct InsertStatement: Sendable {
    let table: TableSchema
    let columns: [String]
    let rows: [[SQLValue]]
    let mode: InsertMode
    let useDefaultValues: Bool
    let upsertClause: UpsertClause?

    public init(
        table: TableSchema,
        columns: [String],
        rows: [[SQLValue]],
        mode: InsertMode = .insert,
        useDefaultValues: Bool = false,
        upsertClause: UpsertClause? = nil
    ) {
        self.table = table
        self.columns = columns
        self.rows = rows
        self.mode = mode
        self.useDefaultValues = useDefaultValues
        self.upsertClause = upsertClause
    }

    public func onConflictDoNothing(columns: [String]? = nil) -> InsertStatement {
        InsertStatement(
            table: table,
            columns: self.columns,
            rows: rows,
            mode: mode,
            useDefaultValues: useDefaultValues,
            upsertClause: UpsertClause(conflictColumns: columns, action: .doNothing)
        )
    }

    public func onConflictUpdate(
        columns: [String]? = nil,
        assignments: [UpdateAssignment]
    ) -> InsertStatement {
        InsertStatement(
            table: table,
            columns: self.columns,
            rows: rows,
            mode: mode,
            useDefaultValues: useDefaultValues,
            upsertClause: UpsertClause(
                conflictColumns: columns,
                action: .update(assignments: assignments)
            )
        )
    }
}

public struct UpdateAssignment: Sendable, Equatable {
    let column: String
    let value: Expression
}

public struct UpdateStatement: Sendable {
    let table: TableSchema
    let assignments: [UpdateAssignment]
    let whereClause: Expression?
    let mode: UpdateMode

    public init(
        table: TableSchema,
        assignments: [UpdateAssignment],
        whereClause: Expression? = nil,
        mode: UpdateMode = .update
    ) {
        self.table = table
        self.assignments = assignments
        self.whereClause = whereClause
        self.mode = mode
    }
}

public struct DeleteStatement: Sendable {
    let table: TableSchema
    let whereClause: Expression?

    public init(table: TableSchema, whereClause: Expression? = nil) {
        self.table = table
        self.whereClause = whereClause
    }
}

public enum DMLStatement: Sendable {
    case insert(InsertStatement)
    case update(UpdateStatement)
    case delete(DeleteStatement)
}

extension Column where T: SQLRepresentable {
    public func set(_ value: T) -> UpdateAssignment {
        UpdateAssignment(column: name, value: .literal(T.sqlValue(value)))
    }

    public func set(_ expression: Expression) -> UpdateAssignment {
        UpdateAssignment(column: name, value: expression)
    }

    public var excluded: Expression {
        .excludedColumn(name)
    }
}

extension TableSchema {
    public func insert(
        _ values: [SQLValue],
        mode: InsertMode = .insert
    ) -> InsertStatement {
        InsertStatement(
            table: self,
            columns: columns.map(\.name),
            rows: [values],
            mode: mode
        )
    }

    public func insert(
        columns: [String],
        rows: [[SQLValue]],
        mode: InsertMode = .insert
    ) -> InsertStatement {
        InsertStatement(table: self, columns: columns, rows: rows, mode: mode)
    }

    public func insert(
        columns: [any ColumnRepresentable],
        rows: [[SQLValue]],
        mode: InsertMode = .insert
    ) -> InsertStatement {
        InsertStatement(
            table: self,
            columns: columns.map(\.name),
            rows: rows,
            mode: mode
        )
    }

    public func insertDefaultValues(mode: InsertMode = .insert) -> InsertStatement {
        InsertStatement(
            table: self,
            columns: [],
            rows: [],
            mode: mode,
            useDefaultValues: true
        )
    }

    public func update(
        assignments: [UpdateAssignment],
        where whereClause: Expression? = nil,
        mode: UpdateMode = .update
    ) -> UpdateStatement {
        UpdateStatement(
            table: self,
            assignments: assignments,
            whereClause: whereClause,
            mode: mode
        )
    }

    public func delete(where whereClause: Expression? = nil) -> DeleteStatement {
        DeleteStatement(table: self, whereClause: whereClause)
    }
}
