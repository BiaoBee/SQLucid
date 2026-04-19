//
//  Query.swift
//  SQL
//
//  Created by Biao Luo on 19/04/2026.
//

import Foundation

public enum JoinKind: Sendable {
    case inner
    case left

    public var sqlToken: String {
        switch self {
        case .inner: "INNER JOIN"
        case .left: "LEFT JOIN"
        }
    }
}

public struct JoinClause: Sendable {
    let kind: JoinKind
    let source: TableSource
    let on: Expression
}

public struct Query: Sendable {
    let from: TableSource
    let selectedColumns: [any ColumnRepresentable]
    let joins: [JoinClause]
    let whereClause: Expression?

    public init(
        from: TableSource,
        selectedColumns: [any ColumnRepresentable] = [],
        joins: [JoinClause] = [],
        whereClause: Expression? = nil
    ) {
        self.from = from
        self.selectedColumns = selectedColumns
        self.joins = joins
        self.whereClause = whereClause
    }

    public func selecting(_ columns: [any ColumnRepresentable]) -> Query {
        Query(from: from, selectedColumns: columns, joins: joins, whereClause: whereClause)
    }

    public func `where`(_ expression: Expression) -> Query {
        Query(from: from, selectedColumns: selectedColumns, joins: joins, whereClause: expression)
    }

    public func join(_ source: TableSource, on expression: Expression) -> Query {
        Query(
            from: from,
            selectedColumns: selectedColumns,
            joins: joins + [JoinClause(kind: .inner, source: source, on: expression)],
            whereClause: whereClause
        )
    }

    public func leftJoin(_ source: TableSource, on expression: Expression) -> Query {
        Query(
            from: from,
            selectedColumns: selectedColumns,
            joins: joins + [JoinClause(kind: .left, source: source, on: expression)],
            whereClause: whereClause
        )
    }
}

extension TableSchema {
    public func select(_ columns: [any ColumnRepresentable] = []) -> Query {
        Query(from: TableSource(schema: self), selectedColumns: columns)
    }
}
