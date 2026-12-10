//
//  SQLExpression.swift
//  SQL
//

import Foundation

/// A value that can appear wherever SQL expects a typed expression: a column or a computed
/// expression. Operators and SQL functions are defined on this protocol, so they work on both.
public protocol SQLOperand<Value>: Selectable {
  associatedtype Value: SQLRepresentable & Sendable
}

/// A SQL expression whose result has the Swift type `Value`.
///
/// The type is what lets the compiler reject `User.name.upper() == 5`, or a `WHERE` on something
/// that isn't a condition.
public struct SQLExpression<Value: SQLRepresentable & Sendable>: SQLOperand {
  let node: Expression

  init(_ node: Expression) {
    self.node = node
  }

  public var sqlExpression: AnySQLExpression {
    AnySQLExpression(node)
  }
}

// MARK: - Comparisons

private func compare<L: SQLOperand>(
  _ lhs: L,
  _ comparisonOperator: ComparisonOperator,
  _ rhs: L.Value
) -> SQLExpression<Bool> {
  SQLExpression(.comparison(comparisonOperator, lhs.node, .literal(L.Value.sqlValue(rhs))))
}

private func compare<L: SQLOperand, R: SQLOperand>(
  _ lhs: L,
  _ comparisonOperator: ComparisonOperator,
  _ rhs: R
) -> SQLExpression<Bool> where L.Value == R.Value {
  SQLExpression(.comparison(comparisonOperator, lhs.node, rhs.node))
}

public func == <L: SQLOperand>(lhs: L, rhs: L.Value) -> SQLExpression<Bool> {
  compare(lhs, .equals, rhs)
}

public func != <L: SQLOperand>(lhs: L, rhs: L.Value) -> SQLExpression<Bool> {
  compare(lhs, .notEquals, rhs)
}

public func < <L: SQLOperand>(lhs: L, rhs: L.Value) -> SQLExpression<Bool> {
  compare(lhs, .lessThan, rhs)
}

public func <= <L: SQLOperand>(lhs: L, rhs: L.Value) -> SQLExpression<Bool> {
  compare(lhs, .lessThanOrEqual, rhs)
}

public func > <L: SQLOperand>(lhs: L, rhs: L.Value) -> SQLExpression<Bool> {
  compare(lhs, .greaterThan, rhs)
}

public func >= <L: SQLOperand>(lhs: L, rhs: L.Value) -> SQLExpression<Bool> {
  compare(lhs, .greaterThanOrEqual, rhs)
}

public func == <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value == R.Value {
  compare(lhs, .equals, rhs)
}

public func != <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value == R.Value {
  compare(lhs, .notEquals, rhs)
}

public func < <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value == R.Value {
  compare(lhs, .lessThan, rhs)
}

public func <= <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value == R.Value {
  compare(lhs, .lessThanOrEqual, rhs)
}

public func > <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value == R.Value {
  compare(lhs, .greaterThan, rhs)
}

public func >= <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value == R.Value {
  compare(lhs, .greaterThanOrEqual, rhs)
}

// MARK: - Numeric comparisons

/// A numeric type that SQL compares by value with the other numeric types, as SQLite compares an
/// `INTEGER` with a `REAL`. It lets `age.avg() > age` compile, comparing a `Double` with an `Int`.
public protocol SQLNumeric: SQLRepresentable & Sendable {}

extension Int: SQLNumeric {}
extension Double: SQLNumeric {}

private func compareNumeric<L: SQLOperand, R: SQLOperand>(
  _ lhs: L,
  _ comparisonOperator: ComparisonOperator,
  _ rhs: R
) -> SQLExpression<Bool> where L.Value: SQLNumeric, R.Value: SQLNumeric {
  SQLExpression(.comparison(comparisonOperator, lhs.node, rhs.node))
}

public func == <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value: SQLNumeric, R.Value: SQLNumeric {
  compareNumeric(lhs, .equals, rhs)
}

public func != <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value: SQLNumeric, R.Value: SQLNumeric {
  compareNumeric(lhs, .notEquals, rhs)
}

public func < <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value: SQLNumeric, R.Value: SQLNumeric {
  compareNumeric(lhs, .lessThan, rhs)
}

public func <= <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value: SQLNumeric, R.Value: SQLNumeric {
  compareNumeric(lhs, .lessThanOrEqual, rhs)
}

public func > <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value: SQLNumeric, R.Value: SQLNumeric {
  compareNumeric(lhs, .greaterThan, rhs)
}

public func >= <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value: SQLNumeric, R.Value: SQLNumeric {
  compareNumeric(lhs, .greaterThanOrEqual, rhs)
}

// MARK: - Boolean composition

public prefix func ! <E: SQLOperand>(expression: E) -> SQLExpression<Bool> where E.Value == Bool {
  SQLExpression(.not(expression.node))
}

public func && <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value == Bool, R.Value == Bool {
  SQLExpression(.and(lhs.node, rhs.node))
}

public func || <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value == Bool, R.Value == Bool {
  SQLExpression(.or(lhs.node, rhs.node))
}

// MARK: - Predicates

extension SQLOperand {
  public var isNull: SQLExpression<Bool> {
    SQLExpression(.isNull(node))
  }

  public var isNotNull: SQLExpression<Bool> {
    SQLExpression(.isNotNull(node))
  }

  public func isIn(_ values: [Value]) -> SQLExpression<Bool> {
    SQLExpression(.membership(.inList, node, values.map { .literal(Value.sqlValue($0)) }))
  }

  public func isNotIn(_ values: [Value]) -> SQLExpression<Bool> {
    SQLExpression(.membership(.notInList, node, values.map { .literal(Value.sqlValue($0)) }))
  }

  public func isIn<E: SQLOperand>(_ values: [E]) -> SQLExpression<Bool> where E.Value == Value {
    SQLExpression(.membership(.inList, node, values.map(\.node)))
  }

  public func isNotIn<E: SQLOperand>(_ values: [E]) -> SQLExpression<Bool> where E.Value == Value {
    SQLExpression(.membership(.notInList, node, values.map(\.node)))
  }

  public func between(_ lower: Value, _ upper: Value) -> SQLExpression<Bool> {
    range(.literal(Value.sqlValue(lower)), .literal(Value.sqlValue(upper)), negated: false)
  }

  public func notBetween(_ lower: Value, _ upper: Value) -> SQLExpression<Bool> {
    range(.literal(Value.sqlValue(lower)), .literal(Value.sqlValue(upper)), negated: true)
  }

  public func between<L: SQLOperand, U: SQLOperand>(
    _ lower: L,
    _ upper: U
  ) -> SQLExpression<Bool> where L.Value == Value, U.Value == Value {
    range(lower.node, upper.node, negated: false)
  }

  public func notBetween<L: SQLOperand, U: SQLOperand>(
    _ lower: L,
    _ upper: U
  ) -> SQLExpression<Bool> where L.Value == Value, U.Value == Value {
    range(lower.node, upper.node, negated: true)
  }

  private func range(_ lower: Expression, _ upper: Expression, negated: Bool)
    -> SQLExpression<Bool>
  {
    SQLExpression(.between(node, lower: lower, upper: upper, negated: negated))
  }
}

extension SQLOperand where Value == String {
  public func like(_ pattern: String) -> SQLExpression<Bool> {
    SQLExpression(.patternMatch(.like, node, .literal(.text(pattern))))
  }

  public func notLike(_ pattern: String) -> SQLExpression<Bool> {
    SQLExpression(.patternMatch(.notLike, node, .literal(.text(pattern))))
  }

  public func like(_ pattern: some SQLOperand<String>) -> SQLExpression<Bool> {
    SQLExpression(.patternMatch(.like, node, pattern.node))
  }

  public func notLike(_ pattern: some SQLOperand<String>) -> SQLExpression<Bool> {
    SQLExpression(.patternMatch(.notLike, node, pattern.node))
  }
}

// MARK: - Functions

extension SQLOperand {
  public func count() -> SQLExpression<Int> {
    SQLExpression(node.count())
  }

  public func min() -> SQLExpression<Value> {
    SQLExpression(node.min())
  }

  public func max() -> SQLExpression<Value> {
    SQLExpression(node.max())
  }

  /// `COALESCE` with one fallback. Chain calls for more, mixing values, columns and expressions:
  /// `name.coalesce(with: nick).coalesce(with: "x")` renders `COALESCE("name", "nick", 'x')`.
  ///
  /// One fallback per call is what lets them mix on every supported OS, and it means a call with
  /// no fallback, which SQLite rejects, can't be written.
  public func coalesce(with fallback: Value) -> SQLExpression<Value> {
    coalescing(.literal(Value.sqlValue(fallback)))
  }

  /// `COALESCE` with one fallback. See `coalesce(with:)` taking a value.
  public func coalesce(with fallback: some SQLOperand<Value>) -> SQLExpression<Value> {
    coalescing(fallback.node)
  }

  /// Adds the fallback to an existing `COALESCE` rather than nesting one, since the result is the
  /// same either way.
  private func coalescing(_ fallback: Expression) -> SQLExpression<Value> {
    if case .functionCall(let call) = node, call.name == .coalesce {
      return SQLExpression(
        .functionCall(
          SQLFunctionCall(name: .coalesce, arguments: call.arguments + [.expression(fallback)])))
    }

    return SQLExpression(node.coalesce(with: [fallback]))
  }
}

extension SQLOperand where Value == String {
  public func lower() -> SQLExpression<String> {
    SQLExpression(node.lower())
  }

  public func upper() -> SQLExpression<String> {
    SQLExpression(node.upper())
  }

  public func length() -> SQLExpression<Int> {
    SQLExpression(node.length())
  }
}

extension SQLOperand where Value == Data {
  /// The number of bytes.
  public func length() -> SQLExpression<Int> {
    SQLExpression(node.length())
  }
}

extension SQLOperand where Value: Numeric {
  public func sum() -> SQLExpression<Value> {
    SQLExpression(node.sum())
  }

  public func avg() -> SQLExpression<Double> {
    SQLExpression(node.avg())
  }
}

extension SQLOperand where Value: SignedNumeric {
  public func abs() -> SQLExpression<Value> {
    SQLExpression(node.abs())
  }
}

// MARK: - COUNT(*)

/// The type of the `*` in `COUNT(*)`. Only the `*` operator produces a function of the shape
/// `COUNT` takes, so `COUNT(+)` doesn't compile.
public struct SQLStar: Sendable {
  public static func * (lhs: SQLStar, rhs: SQLStar) -> SQLStar { lhs }
}

public func COUNT(_ star: (SQLStar, SQLStar) -> SQLStar) -> SQLExpression<Int> {
  SQLExpression(.functionCall(SQLFunctionCall(name: .count, arguments: [.star])))
}
