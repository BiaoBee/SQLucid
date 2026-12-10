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

  public func selecting(_ items: [any Selectable]) -> Query {
    Query(
      from: from,
      selectedItems: items.map(\.node),
      joins: joins,
      whereClause: whereClause
    )
  }

  public func `where`(_ condition: some SQLOperand<Bool>) -> Query {
    Query(from: from, selectedItems: selectedItems, joins: joins, whereClause: condition.node)
  }

  public func join(_ source: TableSource, on condition: some SQLOperand<Bool>) -> Query {
    Query(
      from: from,
      selectedItems: selectedItems,
      joins: joins + [JoinClause(kind: .inner, source: source, on: condition.node)],
      whereClause: whereClause
    )
  }

  public func leftJoin(_ source: TableSource, on condition: some SQLOperand<Bool>) -> Query {
    Query(
      from: from,
      selectedItems: selectedItems,
      joins: joins + [JoinClause(kind: .left, source: source, on: condition.node)],
      whereClause: whereClause
    )
  }
}

extension TableSchema {
  public func select(_ items: [any Selectable] = []) -> Query {
    Query(from: TableSource(schema: self)).selecting(items)
  }
}

extension Query {
  public func join<T: SQLTable>(_ table: T.Type, on condition: some SQLOperand<Bool>) -> Query {
    join(TableSource(schema: T.schema), on: condition)
  }

  public func join(_ alias: some SQLTableAlias, on condition: some SQLOperand<Bool>) -> Query {
    join(alias.tableSource, on: condition)
  }

  public func leftJoin<T: SQLTable>(_ table: T.Type, on condition: some SQLOperand<Bool>) -> Query {
    leftJoin(TableSource(schema: T.schema), on: condition)
  }

  public func leftJoin(_ alias: some SQLTableAlias, on condition: some SQLOperand<Bool>) -> Query {
    leftJoin(alias.tableSource, on: condition)
  }
}
