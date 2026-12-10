//
//  SelectDSL.swift
//  SQL
//
//  Created by Biao Luo on 17/05/2026.
//

import Foundation

public enum SelectClause: Sendable {
  case columns([AnySQLExpression])
  case from(TableSource)
  case whereClause(AnySQLExpression)
}

public protocol SelectClauseConvertible: Sendable {
  var selectClause: SelectClause { get }
}

@resultBuilder
public enum SelectBuilder {
  public static func buildBlock(_ components: SelectClause...) -> [SelectClause] {
    components
  }

  public static func buildExpression(_ expression: some SelectClauseConvertible) -> SelectClause {
    expression.selectClause
  }
}

@resultBuilder
public enum SelectItemBuilder {
  public static func buildBlock(_ components: AnySQLExpression...) -> [AnySQLExpression] {
    components
  }

  public static func buildExpression(_ expression: some Selectable) -> AnySQLExpression {
    expression.sqlExpression
  }
}

@resultBuilder
public enum PredicateBuilder {
  public static func buildBlock(_ components: AnySQLExpression...) -> AnySQLExpression {
    guard let first = components.first else {
      preconditionFailure("Where requires at least one predicate")
    }

    return components.dropFirst().reduce(first) { partial, expression in
      AnySQLExpression(.and(partial.node, expression.node))
    }
  }

  public static func buildExpression(_ condition: some SQLOperand<Bool>) -> AnySQLExpression {
    condition.sqlExpression
  }
}

public struct Columns: SelectClauseConvertible, Sendable {
  let items: [AnySQLExpression]

  public init(@SelectItemBuilder _ content: () -> [AnySQLExpression]) {
    self.items = content()
  }

  public var selectClause: SelectClause {
    .columns(items)
  }
}

public struct From: SelectClauseConvertible, Sendable {
  let source: TableSource

  public init(_ schema: TableSchema) {
    self.source = TableSource(schema: schema)
  }

  public init(_ source: TableSource) {
    self.source = source
  }

  public var selectClause: SelectClause {
    .from(source)
  }
}

public struct Where: SelectClauseConvertible, Sendable {
  let expression: AnySQLExpression

  public init(@PredicateBuilder _ content: () -> AnySQLExpression) {
    self.expression = content()
  }

  public var selectClause: SelectClause {
    .whereClause(expression)
  }
}

public struct Select: Sendable {
  public let query: Query

  public init(@SelectBuilder _ content: () -> [SelectClause]) {
    let clauses = content()
    var selectedItems: [Expression]?
    var from: TableSource?
    var whereClause: Expression?

    for clause in clauses {
      switch clause {
      case .columns(let items):
        precondition(selectedItems == nil, "Select supports exactly one Columns clause")
        selectedItems = items.map(\.node)
      case .from(let source):
        precondition(from == nil, "Select supports exactly one From clause")
        from = source
      case .whereClause(let expression):
        precondition(whereClause == nil, "Select supports at most one Where clause")
        whereClause = expression.node
      }
    }

    guard let from else {
      preconditionFailure("Select requires a From clause")
    }

    guard let selectedItems else {
      preconditionFailure("Select requires a Columns clause")
    }

    precondition(!selectedItems.isEmpty, "Columns requires at least one item")

    self.query = Query(from: from, selectedItems: selectedItems, whereClause: whereClause)
  }
}
