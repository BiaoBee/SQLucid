//
//  Expression.swift
//  SQLucid
//
//  Created by Biao Luo on 19/04/2026.
//

import Foundation

/// A value as SQL stores it. A custom `SQLRepresentable` type converts itself to one.
public enum SQLValue: Sendable, Equatable {
  /// 64 bits on every platform, as SQLite stores integers, although `Int` is 32 bits on watchOS's
  /// arm64_32.
  case integer(Int64)
  case double(Double)
  case text(String)
  case boolean(Bool)
  case timestamp(Date)
  case blob(Data)
  case null
}

extension SQLValue {
  /// An `Int` as an integer, so a custom type stored as an `Int` needn't convert it.
  public static func integer(_ value: Int) -> SQLValue {
    .integer(Int64(value))
  }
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

/// `AND` or `OR`, which give the same result however a chain of them is grouped.
enum LogicalOperator: String, Sendable {
  case and = "AND"
  case or = "OR"
}

/// A node of the AST, made by the functions below so that it knows its depth.
///
/// Depth is limited where nodes are made, not where they are rendered: just freeing a tree a few
/// thousand levels deep overflows the stack of a secondary thread.
struct Expression: Sendable, Equatable {
  indirect enum Kind: Sendable, Equatable {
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
    case logical(LogicalOperator, Expression, Expression)
    /// In place of a node past `depthLimit`. Rendering it throws.
    case tooDeep
  }

  /// SQLite itself stops at 1,000 levels or fewer, and at about 30 to 90 on iOS 17 and 18. This is
  /// well short of where freeing or comparing a tree overflows a 512 KB stack.
  static let depthLimit = 200

  let kind: Kind
  private let depth: Int
  /// How many conditions an `AND` or `OR` node joins, counting through nodes of the same operator.
  private let termCount: Int

  private init(_ kind: Kind, termCount: Int = 1) {
    let depth = 1 + (kind.children.lazy.map(\.depth).max() ?? 0)
    let isTooDeep = depth > Self.depthLimit
    self.kind = isTooDeep ? .tooDeep : kind
    // Staying at the limit makes each node above this one too deep as well.
    self.depth = isTooDeep ? Self.depthLimit : depth
    self.termCount = termCount
  }

  static func column(_ name: String) -> Self { Self(.column(name)) }

  static func qualifiedColumn(_ reference: ColumnReference) -> Self {
    Self(.qualifiedColumn(reference))
  }

  static func excludedColumn(_ reference: ColumnReference) -> Self {
    Self(.excludedColumn(reference))
  }

  static func literal(_ value: SQLValue) -> Self { Self(.literal(value)) }

  static func functionCall(_ call: SQLFunctionCall) -> Self { Self(.functionCall(call)) }

  static func arithmetic(_ op: ArithmeticOperator, _ lhs: Self, _ rhs: Self) -> Self {
    Self(.arithmetic(op, lhs, rhs))
  }

  static func castToReal(_ operand: Self) -> Self { Self(.castToReal(operand)) }

  static func comparison(_ op: ComparisonOperator, _ lhs: Self, _ rhs: Self) -> Self {
    Self(.comparison(op, lhs, rhs))
  }

  static func patternMatch(_ op: PatternMatchOperator, _ lhs: Self, _ rhs: Self) -> Self {
    Self(.patternMatch(op, lhs, rhs))
  }

  static func membership(_ op: MembershipOperator, _ lhs: Self, _ list: [Self]) -> Self {
    Self(.membership(op, lhs, list))
  }

  static func between(_ operand: Self, lower: Self, upper: Self, negated: Bool) -> Self {
    Self(.between(operand, lower: lower, upper: upper, negated: negated))
  }

  static func isNull(_ operand: Self) -> Self { Self(.isNull(operand)) }

  static func isNotNull(_ operand: Self) -> Self { Self(.isNotNull(operand)) }

  static func not(_ operand: Self) -> Self { Self(.not(operand)) }

  static func and(_ lhs: Self, _ rhs: Self) -> Self { joined(.and, lhs, rhs) }

  static func or(_ lhs: Self, _ rhs: Self) -> Self { joined(.or, lhs, rhs) }

  /// Joins two conditions, keeping a chain built left to right about log n deep: `rhs` moves into
  /// the right half of `lhs` while that half is the smaller one. So four conditions become
  /// `((a AND b) AND (c AND d))`, and the order of the conditions, and their values, is unchanged.
  private static func joined(_ op: LogicalOperator, _ lhs: Self, _ rhs: Self) -> Self {
    if case .logical(op, let left, let right) = lhs.kind,
      right.terms(of: op) + rhs.terms(of: op) <= left.terms(of: op)
    {
      return node(op, left, joined(op, right, rhs))
    }
    return node(op, lhs, rhs)
  }

  private static func node(_ op: LogicalOperator, _ lhs: Self, _ rhs: Self) -> Self {
    Self(.logical(op, lhs, rhs), termCount: lhs.terms(of: op) + rhs.terms(of: op))
  }

  private func terms(of op: LogicalOperator) -> Int {
    if case .logical(op, _, _) = kind { termCount } else { 1 }
  }
}

extension Expression.Kind {
  /// The nodes directly below, in the order SQL writes them.
  var children: [Expression] {
    switch self {
    case .column, .qualifiedColumn, .excludedColumn, .literal, .tooDeep:
      []
    case .functionCall(let call):
      call.arguments.compactMap { argument in
        if case .expression(let expression) = argument { expression } else { nil }
      }
    case .arithmetic(_, let lhs, let rhs), .comparison(_, let lhs, let rhs),
      .patternMatch(_, let lhs, let rhs), .logical(_, let lhs, let rhs):
      [lhs, rhs]
    case .membership(_, let lhs, let list):
      [lhs] + list
    case .between(let operand, let lower, let upper, _):
      [operand, lower, upper]
    case .castToReal(let operand), .isNull(let operand), .isNotNull(let operand),
      .not(let operand):
      [operand]
    }
  }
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
