//
//  SelectDSL.swift
//  SQL
//
//  Created by Biao Luo on 17/05/2026.
//

import Foundation

public enum SelectClause: Sendable {
  case columns([Expression])
  case from(TableSource)
  case whereClause(Expression)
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
  public static func buildBlock(_ components: Expression...) -> [Expression] {
    components
  }

  public static func buildExpression(_ expression: some Selectable) -> Expression {
    expression.selectionExpression
  }
}

@resultBuilder
public enum PredicateBuilder {
  public static func buildBlock(_ components: Expression...) -> Expression {
    guard let first = components.first else {
      preconditionFailure("Where requires at least one predicate")
    }

    return components.dropFirst().reduce(first) { partial, expression in
      partial && expression
    }
  }
}

public struct Columns: SelectClauseConvertible, Sendable {
  let items: [Expression]

  public init(@SelectItemBuilder _ content: () -> [Expression]) {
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
  let expression: Expression

  public init(@PredicateBuilder _ content: () -> Expression) {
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
        selectedItems = items
      case .from(let source):
        precondition(from == nil, "Select supports exactly one From clause")
        from = source
      case .whereClause(let expression):
        precondition(whereClause == nil, "Select supports at most one Where clause")
        whereClause = expression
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
