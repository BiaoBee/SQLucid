//
//  Query.swift
//  SQLucid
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

/// One line of an `ORDER_BY { … }` block: a column or expression and its direction, made with
/// `ascending()` or `descending()`. Its contents are internal to this library.
public struct SQLOrdering: Sendable {
  enum Direction: Sendable {
    case ascending
    case descending

    var sqlToken: String {
      switch self {
      case .ascending: "ASC"
      case .descending: "DESC"
      }
    }
  }

  let node: Expression
  let direction: Direction
}

extension SQLOperand {
  /// Sorts by this from low to high, in an `ORDER_BY { … }` block. SQLite sorts `NULL` first.
  public func ascending() -> SQLOrdering {
    SQLOrdering(node: node, direction: .ascending)
  }

  /// Sorts by this from high to low, in an `ORDER_BY { … }` block. SQLite sorts `NULL` last.
  public func descending() -> SQLOrdering {
    SQLOrdering(node: node, direction: .descending)
  }
}

/// The most rows a query returns, and how many it skips first. Rendering checks the values.
struct LimitClause: Sendable {
  let count: Int
  let offset: Int?
}

/// A `SELECT` query, written like SQL with `Query { SELECT … FROM … WHERE … }`. Render it with
/// `SQLRenderer.render(_:)`.
public struct Query: Sendable {
  // Each clause has a default, and the methods below copy the query and change one clause, so a
  // new clause only needs a property here and its own method.
  var from: TableSource
  var selectedItems: [Expression] = []
  var isDistinct = false
  var joins: [JoinClause] = []
  var whereClause: Expression?
  var groupings: [Expression] = []
  var havingClause: Expression?
  var orderings: [SQLOrdering] = []
  var limit: LimitClause?

  init(from: TableSource, selectedItems: [Expression] = []) {
    self.from = from
    self.selectedItems = selectedItems
  }

  func selecting(_ items: [any Selectable]) -> Query {
    var query = self
    query.selectedItems = items.map(\.node)
    return query
  }

  func distinct(_ isDistinct: Bool = true) -> Query {
    var query = self
    query.isDistinct = isDistinct
    return query
  }

  func `where`(_ condition: some SQLOperand<Bool>) -> Query {
    filtered(by: condition.node)
  }

  func join(_ source: TableSource, on condition: some SQLOperand<Bool>) -> Query {
    adding(JoinClause(kind: .inner, source: source, on: condition.node))
  }

  func leftJoin(_ source: TableSource, on condition: some SQLOperand<Bool>) -> Query {
    adding(JoinClause(kind: .left, source: source, on: condition.node))
  }

  func adding(_ join: JoinClause) -> Query {
    var query = self
    query.joins.append(join)
    return query
  }

  func filtered(by condition: Expression?) -> Query {
    var query = self
    query.whereClause = condition
    return query
  }

  func grouped(by groupings: [Expression]) -> Query {
    var query = self
    query.groupings = groupings
    return query
  }

  func having(_ condition: Expression?) -> Query {
    var query = self
    query.havingClause = condition
    return query
  }

  func ordered(by orderings: [SQLOrdering]) -> Query {
    var query = self
    query.orderings = orderings
    return query
  }

  func limited(to limit: LimitClause) -> Query {
    var query = self
    query.limit = limit
    return query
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
