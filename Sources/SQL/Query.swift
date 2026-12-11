//
//  Query.swift
//  SQL
//
//  Created by Biao Luo on 19/04/2026.
//

import Foundation

/// Something that can be selected: a column or an expression.
public protocol Selectable: Sendable {
  var sqlExpression: AnySQLExpression { get }
}

/// An expression with its value type erased. Its contents are internal to this library.
public struct AnySQLExpression: Sendable {
  let node: Expression

  init(_ node: Expression) {
    self.node = node
  }
}

extension Selectable {
  var node: Expression {
    sqlExpression.node
  }
}

enum JoinKind: Sendable {
  case inner
  case left

  var sqlToken: String {
    switch self {
    case .inner: "INNER JOIN"
    case .left: "LEFT JOIN"
    }
  }
}

struct JoinClause: Sendable {
  let kind: JoinKind
  let source: TableSource
  let on: Expression
}

/// A `SELECT` query, written like SQL with `Query { SELECT … FROM … WHERE … }`. Render it with
/// `SQLRenderer.render(_:)`.
public struct Query: Sendable {
  let from: TableSource
  let selectedItems: [Expression]
  let joins: [JoinClause]
  let whereClause: Expression?

  init(
    from: TableSource,
    selectedItems: [Expression] = [],
    joins: [JoinClause] = [],
    whereClause: Expression? = nil
  ) {
    self.from = from
    self.selectedItems = selectedItems
    self.joins = joins
    self.whereClause = whereClause
  }

  func selecting(_ items: [any Selectable]) -> Query {
    Query(
      from: from,
      selectedItems: items.map(\.node),
      joins: joins,
      whereClause: whereClause
    )
  }

  func `where`(_ condition: some SQLOperand<Bool>) -> Query {
    Query(from: from, selectedItems: selectedItems, joins: joins, whereClause: condition.node)
  }

  func join(_ source: TableSource, on condition: some SQLOperand<Bool>) -> Query {
    Query(
      from: from,
      selectedItems: selectedItems,
      joins: joins + [JoinClause(kind: .inner, source: source, on: condition.node)],
      whereClause: whereClause
    )
  }

  func leftJoin(_ source: TableSource, on condition: some SQLOperand<Bool>) -> Query {
    Query(
      from: from,
      selectedItems: selectedItems,
      joins: joins + [JoinClause(kind: .left, source: source, on: condition.node)],
      whereClause: whereClause
    )
  }
}

extension TableSchema {
  func select(_ items: [any Selectable] = []) -> Query {
    Query(from: TableSource(schema: self)).selecting(items)
  }
}

extension Query {
  func join<T: SQLTable>(_ table: T.Type, on condition: some SQLOperand<Bool>) -> Query {
    join(TableSource(schema: T.schema), on: condition)
  }

  func join(_ alias: some SQLTableAlias, on condition: some SQLOperand<Bool>) -> Query {
    join(alias.tableSource, on: condition)
  }

  func leftJoin<T: SQLTable>(_ table: T.Type, on condition: some SQLOperand<Bool>) -> Query {
    leftJoin(TableSource(schema: T.schema), on: condition)
  }

  func leftJoin(_ alias: some SQLTableAlias, on condition: some SQLOperand<Bool>) -> Query {
    leftJoin(alias.tableSource, on: condition)
  }
}
