//
//  Expression.swift
//  SQLucid
//
//  Created by Biao Luo on 19/04/2026.
//

import Foundation

/// A value as SQL stores it. A custom `SQLRepresentable` type converts itself to one.
public enum SQLValue: Sendable, Equatable {
  case integer(Int)
  case double(Double)
  case text(String)
  case boolean(Bool)
  case timestamp(Date)
  case blob(Data)
  case null
}

struct ColumnReference: Sendable, Equatable {
  let table: String?
  let name: String
}

enum ComparisonOperator: Sendable, Equatable {
  case equals
  case notEquals
  case lessThan
  case lessThanOrEqual
  case greaterThan
  case greaterThanOrEqual
  case `is`
  case isNot

  var sqlToken: String {
    switch self {
    case .equals: "="
    case .notEquals: "<>"
    case .lessThan: "<"
    case .lessThanOrEqual: "<="
    case .greaterThan: ">"
    case .greaterThanOrEqual: ">="
    case .is: "IS"
    case .isNot: "IS NOT"
    }
  }
}

enum PatternMatchOperator: Sendable, Equatable {
  case like
  case notLike

  var sqlToken: String {
    switch self {
    case .like: "LIKE"
    case .notLike: "NOT LIKE"
    }
  }
}

enum ArithmeticOperator: String, Sendable {
  case add = "+"
  case subtract = "-"
  case multiply = "*"
  case divide = "/"
  case remainder = "%"
}

enum MembershipOperator: Sendable, Equatable {
  case inList
  case notInList

  var sqlTokens: String {
    switch self {
    case .inList: "IN"
    case .notInList: "NOT IN"
    }
  }
}

enum SQLFunctionName: String, Sendable, Equatable {
  case lower = "LOWER"
  case upper = "UPPER"
  case length = "LENGTH"
  case abs = "ABS"
  case coalesce = "COALESCE"
  case count = "COUNT"
  case sum = "SUM"
  case avg = "AVG"
  case min = "MIN"
  case max = "MAX"

  var sqlName: String {
    rawValue
  }
}

enum SQLFunctionArgument: Sendable, Equatable {
  case expression(Expression)
  case star
}

struct SQLFunctionCall: Sendable, Equatable {
  let name: SQLFunctionName
  let arguments: [SQLFunctionArgument]
}

indirect enum Expression: Sendable, Equatable {
  case column(String)
  case qualifiedColumn(ColumnReference)
  /// A column of the row an upsert tried to insert. Its table is kept only to check it.
  case excludedColumn(ColumnReference)
  case literal(SQLValue)
  case functionCall(SQLFunctionCall)
  case arithmetic(ArithmeticOperator, Expression, Expression)
  /// `CAST(… AS REAL)`.
  case castToReal(Expression)
  case comparison(ComparisonOperator, Expression, Expression)
  case patternMatch(PatternMatchOperator, Expression, Expression)
  case membership(MembershipOperator, Expression, [Expression])
  case between(Expression, lower: Expression, upper: Expression, negated: Bool)
  case isNull(Expression)
  case isNotNull(Expression)
  case not(Expression)
  case and(Expression, Expression)
  case or(Expression, Expression)
}

extension Expression: Selectable {
  var sqlExpression: AnySQLExpression { AnySQLExpression(self) }
}

extension Expression {
  func applying(_ name: SQLFunctionName, arguments: [SQLFunctionArgument]) -> Expression {
    .functionCall(SQLFunctionCall(name: name, arguments: arguments))
  }

  func lower() -> Expression {
    applying(.lower, arguments: [.expression(self)])
  }

  func upper() -> Expression {
    applying(.upper, arguments: [.expression(self)])
  }

  func length() -> Expression {
    applying(.length, arguments: [.expression(self)])
  }

  func abs() -> Expression {
    applying(.abs, arguments: [.expression(self)])
  }

  func coalesce(with fallback: [Expression]) -> Expression {
    applying(
      .coalesce, arguments: [.expression(self)] + fallback.map(SQLFunctionArgument.expression))
  }

  func sum() -> Expression {
    applying(.sum, arguments: [.expression(self)])
  }

  func avg() -> Expression {
    applying(.avg, arguments: [.expression(self)])
  }

  func min() -> Expression {
    applying(.min, arguments: [.expression(self)])
  }

  func max() -> Expression {
    applying(.max, arguments: [.expression(self)])
  }

  func count() -> Expression {
    applying(.count, arguments: [.expression(self)])
  }
}
