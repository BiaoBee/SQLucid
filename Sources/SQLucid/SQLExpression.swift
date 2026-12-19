//
//  SQLExpression.swift
//  SQLucid
//

import Foundation

/// A value that can appear wherever SQL expects a typed expression: a column or a computed
/// expression. Operators and SQL functions are defined on this protocol, so they work on both.
public protocol SQLOperand<Value>: Selectable {
  associatedtype Value: SQLRepresentable & Sendable
}

/// A SQL expression whose result has the Swift type `Value`. A `Value` that is optional, such as
/// `String?`, means the result can be `NULL`.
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
//
// `==` and `!=` take a value of the operand's own type, so an optional column takes an optional,
// and a nil becomes `IS NULL` or `IS NOT NULL`. The orderings take the non-optional type, since
// comparing with `NULL` never matches: `email > nil` doesn't compile.
//
// Two operands compare when their non-optional types match, so `Column<Int>` joins
// `Column<Int?>` in either direction. Numeric operands also compare across types.

private func equality<L: SQLOperand>(
  _ lhs: L,
  _ rhs: L.Value,
  negated: Bool
) -> SQLExpression<Bool> {
  let value = L.Value.sqlValue(rhs)
  if value == .null {
    return SQLExpression(negated ? .isNotNull(lhs.node) : .isNull(lhs.node))
  }

  return SQLExpression(.comparison(negated ? .notEquals : .equals, lhs.node, .literal(value)))
}

private func ordering<L: SQLOperand>(
  _ lhs: L,
  _ comparisonOperator: ComparisonOperator,
  _ rhs: L.Value.SQLNonOptional
) -> SQLExpression<Bool> {
  SQLExpression(
    .comparison(comparisonOperator, lhs.node, .literal(L.Value.SQLNonOptional.sqlValue(rhs))))
}

private func compare(
  _ lhs: some SQLOperand,
  _ comparisonOperator: ComparisonOperator,
  _ rhs: some SQLOperand
) -> SQLExpression<Bool> {
  SQLExpression(.comparison(comparisonOperator, lhs.node, rhs.node))
}

/// `IS NULL` when `rhs` is nil, otherwise `=`.
public func == <L: SQLOperand>(lhs: L, rhs: L.Value) -> SQLExpression<Bool> {
  equality(lhs, rhs, negated: false)
}

/// `IS NOT NULL` when `rhs` is nil, otherwise `<>`. Like SQL's `<>`, this doesn't match rows
/// where `lhs` is `NULL`. Use `isNot` to match them too.
public func != <L: SQLOperand>(lhs: L, rhs: L.Value) -> SQLExpression<Bool> {
  equality(lhs, rhs, negated: true)
}

public func < <L: SQLOperand>(lhs: L, rhs: L.Value.SQLNonOptional) -> SQLExpression<Bool> {
  ordering(lhs, .lessThan, rhs)
}

public func <= <L: SQLOperand>(lhs: L, rhs: L.Value.SQLNonOptional) -> SQLExpression<Bool> {
  ordering(lhs, .lessThanOrEqual, rhs)
}

public func > <L: SQLOperand>(lhs: L, rhs: L.Value.SQLNonOptional) -> SQLExpression<Bool> {
  ordering(lhs, .greaterThan, rhs)
}

public func >= <L: SQLOperand>(lhs: L, rhs: L.Value.SQLNonOptional) -> SQLExpression<Bool> {
  ordering(lhs, .greaterThanOrEqual, rhs)
}

@_disfavoredOverload
public func == <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value.SQLNonOptional == R.Value.SQLNonOptional {
  compare(lhs, .equals, rhs)
}

@_disfavoredOverload
public func != <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value.SQLNonOptional == R.Value.SQLNonOptional {
  compare(lhs, .notEquals, rhs)
}

@_disfavoredOverload
public func < <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value.SQLNonOptional == R.Value.SQLNonOptional {
  compare(lhs, .lessThan, rhs)
}

@_disfavoredOverload
public func <= <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value.SQLNonOptional == R.Value.SQLNonOptional {
  compare(lhs, .lessThanOrEqual, rhs)
}

@_disfavoredOverload
public func > <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value.SQLNonOptional == R.Value.SQLNonOptional {
  compare(lhs, .greaterThan, rhs)
}

@_disfavoredOverload
public func >= <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value.SQLNonOptional == R.Value.SQLNonOptional {
  compare(lhs, .greaterThanOrEqual, rhs)
}

// MARK: - Numeric comparisons

public func == <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value: SQLNumeric, R.Value: SQLNumeric {
  compare(lhs, .equals, rhs)
}

public func != <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value: SQLNumeric, R.Value: SQLNumeric {
  compare(lhs, .notEquals, rhs)
}

public func < <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value: SQLNumeric, R.Value: SQLNumeric {
  compare(lhs, .lessThan, rhs)
}

public func <= <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value: SQLNumeric, R.Value: SQLNumeric {
  compare(lhs, .lessThanOrEqual, rhs)
}

public func > <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value: SQLNumeric, R.Value: SQLNumeric {
  compare(lhs, .greaterThan, rhs)
}

public func >= <L: SQLOperand, R: SQLOperand>(
  lhs: L,
  rhs: R
) -> SQLExpression<Bool> where L.Value: SQLNumeric, R.Value: SQLNumeric {
  compare(lhs, .greaterThanOrEqual, rhs)
}

// MARK: - Arithmetic
//
// Both sides have the same numeric type, as in Swift, and the result is optional when either side
// is. `asDouble()` converts an `Int` or `Int64` operand to mix it with a `Double` one.
//
// SQLite returns `NULL` when a divisor is 0. Dividing by a column or expression is therefore always
// optional. Dividing by a value isn't: rendering throws when the value is 0.
//
// SQLite turns an integer result that doesn't fit in 64 bits into a `REAL`, without an error.

private func arithmetic<Result>(
  _ lhs: Expression, _ op: ArithmeticOperator, _ rhs: Expression
) -> SQLExpression<Result> {
  SQLExpression(.arithmetic(op, lhs, rhs))
}

private func literal<T: SQLRepresentable>(_ value: T) -> Expression {
  .literal(T.sqlValue(value))
}

public func + <L: SQLOperand>(
  lhs: L, rhs: L.Value.SQLNonOptional
) -> SQLExpression<L.Value> where L.Value: SQLNumeric {
  arithmetic(lhs.node, .add, literal(rhs))
}

public func + <R: SQLOperand>(
  lhs: R.Value.SQLNonOptional, rhs: R
) -> SQLExpression<R.Value> where R.Value: SQLNumeric {
  arithmetic(literal(lhs), .add, rhs.node)
}

public func + <L: SQLOperand, R: SQLOperand>(
  lhs: L, rhs: R
) -> SQLExpression<L.Value> where L.Value: SQLNumeric, R.Value == L.Value {
  arithmetic(lhs.node, .add, rhs.node)
}

public func + <L: SQLOperand, R: SQLOperand>(
  lhs: L, rhs: R
) -> SQLExpression<L.Value> where L.Value: SQLNumeric, L.Value == R.Value? {
  arithmetic(lhs.node, .add, rhs.node)
}

public func + <L: SQLOperand, R: SQLOperand>(
  lhs: L, rhs: R
) -> SQLExpression<R.Value> where R.Value: SQLNumeric, R.Value == L.Value? {
  arithmetic(lhs.node, .add, rhs.node)
}

public func - <L: SQLOperand>(
  lhs: L, rhs: L.Value.SQLNonOptional
) -> SQLExpression<L.Value> where L.Value: SQLNumeric {
  arithmetic(lhs.node, .subtract, literal(rhs))
}

public func - <R: SQLOperand>(
  lhs: R.Value.SQLNonOptional, rhs: R
) -> SQLExpression<R.Value> where R.Value: SQLNumeric {
  arithmetic(literal(lhs), .subtract, rhs.node)
}

public func - <L: SQLOperand, R: SQLOperand>(
  lhs: L, rhs: R
) -> SQLExpression<L.Value> where L.Value: SQLNumeric, R.Value == L.Value {
  arithmetic(lhs.node, .subtract, rhs.node)
}

public func - <L: SQLOperand, R: SQLOperand>(
  lhs: L, rhs: R
) -> SQLExpression<L.Value> where L.Value: SQLNumeric, L.Value == R.Value? {
  arithmetic(lhs.node, .subtract, rhs.node)
}

public func - <L: SQLOperand, R: SQLOperand>(
  lhs: L, rhs: R
) -> SQLExpression<R.Value> where R.Value: SQLNumeric, R.Value == L.Value? {
  arithmetic(lhs.node, .subtract, rhs.node)
}

public func * <L: SQLOperand>(
  lhs: L, rhs: L.Value.SQLNonOptional
) -> SQLExpression<L.Value> where L.Value: SQLNumeric {
  arithmetic(lhs.node, .multiply, literal(rhs))
}

public func * <R: SQLOperand>(
  lhs: R.Value.SQLNonOptional, rhs: R
) -> SQLExpression<R.Value> where R.Value: SQLNumeric {
  arithmetic(literal(lhs), .multiply, rhs.node)
}

public func * <L: SQLOperand, R: SQLOperand>(
  lhs: L, rhs: R
) -> SQLExpression<L.Value> where L.Value: SQLNumeric, R.Value == L.Value {
  arithmetic(lhs.node, .multiply, rhs.node)
}

public func * <L: SQLOperand, R: SQLOperand>(
  lhs: L, rhs: R
) -> SQLExpression<L.Value> where L.Value: SQLNumeric, L.Value == R.Value? {
  arithmetic(lhs.node, .multiply, rhs.node)
}

public func * <L: SQLOperand, R: SQLOperand>(
  lhs: L, rhs: R
) -> SQLExpression<R.Value> where R.Value: SQLNumeric, R.Value == L.Value? {
  arithmetic(lhs.node, .multiply, rhs.node)
}

/// Rendering throws `SQLRenderError.divisionByZero` when the value is 0. Dividing integers drops the
/// remainder, as in Swift: use `asDouble()` to keep it.
public func / <L: SQLOperand>(
  lhs: L, rhs: L.Value.SQLNonOptional
) -> SQLExpression<L.Value> where L.Value: SQLNumeric {
  arithmetic(lhs.node, .divide, literal(rhs))
}

/// `NULL` when the divisor is 0. Dividing integers drops the remainder, as in Swift: use
/// `asDouble()` to keep it.
public func / <R: SQLOperand>(
  lhs: R.Value.SQLNonOptional, rhs: R
) -> SQLExpression<R.Value.SQLNonOptional?> where R.Value: SQLNumeric {
  arithmetic(literal(lhs), .divide, rhs.node)
}

/// `NULL` when the divisor is 0. Dividing integers drops the remainder, as in Swift: use
/// `asDouble()` to keep it.
public func / <L: SQLOperand, R: SQLOperand>(
  lhs: L, rhs: R
) -> SQLExpression<L.Value.SQLNonOptional?>
where L.Value: SQLNumeric, L.Value.SQLNonOptional == R.Value.SQLNonOptional {
  arithmetic(lhs.node, .divide, rhs.node)
}

/// The remainder of dividing integers, with the sign of the left side, as in Swift. Rendering throws
/// `SQLRenderError.divisionByZero` when the value is 0.
public func % <L: SQLOperand>(
  lhs: L, rhs: L.Value.SQLNonOptional
) -> SQLExpression<L.Value> where L.Value.SQLNonOptional: SQLInteger {
  arithmetic(lhs.node, .remainder, literal(rhs))
}

/// The remainder of dividing integers, with the sign of the left side, as in Swift. `NULL` when
/// the divisor is 0.
public func % <R: SQLOperand>(
  lhs: R.Value.SQLNonOptional, rhs: R
) -> SQLExpression<R.Value.SQLNonOptional?> where R.Value.SQLNonOptional: SQLInteger {
  arithmetic(literal(lhs), .remainder, rhs.node)
}

/// The remainder of dividing integers, with the sign of the left side, as in Swift. `NULL` when
/// the divisor is 0.
public func % <L: SQLOperand, R: SQLOperand>(
  lhs: L, rhs: R
) -> SQLExpression<L.Value.SQLNonOptional?>
where L.Value.SQLNonOptional: SQLInteger, L.Value.SQLNonOptional == R.Value.SQLNonOptional {
  arithmetic(lhs.node, .remainder, rhs.node)
}

/// Without this, `%` on a `Double` reports that it can't be converted to `Int`.
@available(
  *, unavailable,
  message: "the remainder is for Int and Int64: SQLite would drop a Double's fraction first"
)
public func % <L: SQLOperand>(
  lhs: L, rhs: L.Value.SQLNonOptional
) -> SQLExpression<L.Value> where L.Value: SQLNumeric {
  fatalError()
}

extension SQLOperand where Value: SQLInteger {
  /// The integer as a `Double`, `CAST(… AS REAL)`, to calculate with `Double` operands or to divide
  /// without dropping the remainder.
  public func asDouble() -> SQLExpression<Double> {
    SQLExpression(.castToReal(node))
  }
}

extension SQLOperand where Value == Int? {
  /// The integer as a `Double`, `CAST(… AS REAL)`, to calculate with `Double` operands or to divide
  /// without dropping the remainder.
  public func asDouble() -> SQLExpression<Double?> {
    SQLExpression(.castToReal(node))
  }
}

extension SQLOperand where Value == Int64? {
  /// The integer as a `Double`, `CAST(… AS REAL)`, to calculate with `Double` operands or to divide
  /// without dropping the remainder.
  public func asDouble() -> SQLExpression<Double?> {
    SQLExpression(.castToReal(node))
  }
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

  /// `IS`, which treats `NULL`s as equal: `email.is(nil)` matches `NULL` rows.
  public func `is`(_ value: Value) -> SQLExpression<Bool> {
    SQLExpression(.comparison(.is, node, .literal(Value.sqlValue(value))))
  }

  /// `IS NOT`, which treats `NULL`s as equal. Unlike `!=`, `email.isNot("x")` matches rows where
  /// `email` is `NULL`.
  public func isNot(_ value: Value) -> SQLExpression<Bool> {
    SQLExpression(.comparison(.isNot, node, .literal(Value.sqlValue(value))))
  }

  /// `IS`, comparing with a column or expression and treating `NULL`s as equal.
  public func `is`<E: SQLOperand>(_ other: E) -> SQLExpression<Bool>
  where E.Value.SQLNonOptional == Value.SQLNonOptional {
    SQLExpression(.comparison(.is, node, other.node))
  }

  /// `IS NOT`, comparing with a column or expression and treating `NULL`s as equal.
  public func isNot<E: SQLOperand>(_ other: E) -> SQLExpression<Bool>
  where E.Value.SQLNonOptional == Value.SQLNonOptional {
    SQLExpression(.comparison(.isNot, node, other.node))
  }

  // The lists and bounds take non-optional values: a `NULL` in them never matches, and
  // `NOT IN` with a `NULL` matches no rows at all.

  public func isIn(_ values: [Value.SQLNonOptional]) -> SQLExpression<Bool> {
    SQLExpression(.membership(.inList, node, values.map(literal)))
  }

  public func isNotIn(_ values: [Value.SQLNonOptional]) -> SQLExpression<Bool> {
    SQLExpression(.membership(.notInList, node, values.map(literal)))
  }

  public func isIn<E: SQLOperand>(_ values: [E]) -> SQLExpression<Bool>
  where E.Value.SQLNonOptional == Value.SQLNonOptional {
    SQLExpression(.membership(.inList, node, values.map(\.node)))
  }

  public func isNotIn<E: SQLOperand>(_ values: [E]) -> SQLExpression<Bool>
  where E.Value.SQLNonOptional == Value.SQLNonOptional {
    SQLExpression(.membership(.notInList, node, values.map(\.node)))
  }

  public func between(
    _ lower: Value.SQLNonOptional,
    _ upper: Value.SQLNonOptional
  ) -> SQLExpression<Bool> {
    range(literal(lower), literal(upper), negated: false)
  }

  public func notBetween(
    _ lower: Value.SQLNonOptional,
    _ upper: Value.SQLNonOptional
  ) -> SQLExpression<Bool> {
    range(literal(lower), literal(upper), negated: true)
  }

  public func between<L: SQLOperand, U: SQLOperand>(
    _ lower: L,
    _ upper: U
  ) -> SQLExpression<Bool>
  where
    L.Value.SQLNonOptional == Value.SQLNonOptional, U.Value.SQLNonOptional == Value.SQLNonOptional
  {
    range(lower.node, upper.node, negated: false)
  }

  public func notBetween<L: SQLOperand, U: SQLOperand>(
    _ lower: L,
    _ upper: U
  ) -> SQLExpression<Bool>
  where
    L.Value.SQLNonOptional == Value.SQLNonOptional, U.Value.SQLNonOptional == Value.SQLNonOptional
  {
    range(lower.node, upper.node, negated: true)
  }

  private func literal(_ value: Value.SQLNonOptional) -> Expression {
    .literal(Value.SQLNonOptional.sqlValue(value))
  }

  private func range(_ lower: Expression, _ upper: Expression, negated: Bool)
    -> SQLExpression<Bool>
  {
    SQLExpression(.between(node, lower: lower, upper: upper, negated: negated))
  }
}

extension SQLOperand where Value: SQLText {
  public func like(_ pattern: String) -> SQLExpression<Bool> {
    SQLExpression(.patternMatch(.like, node, .literal(.text(pattern))))
  }

  public func notLike(_ pattern: String) -> SQLExpression<Bool> {
    SQLExpression(.patternMatch(.notLike, node, .literal(.text(pattern))))
  }

  public func like<P: SQLOperand>(_ pattern: P) -> SQLExpression<Bool> where P.Value: SQLText {
    SQLExpression(.patternMatch(.like, node, pattern.node))
  }

  public func notLike<P: SQLOperand>(_ pattern: P) -> SQLExpression<Bool> where P.Value: SQLText {
    SQLExpression(.patternMatch(.notLike, node, pattern.node))
  }
}

// MARK: - Functions

extension SQLOperand {
  /// The number of rows where the operand isn't `NULL`.
  public func count() -> SQLExpression<Int> {
    SQLExpression(node.count())
  }

  /// Optional, because `MIN` of no rows is `NULL`.
  public func min() -> SQLExpression<Value.SQLNonOptional?> {
    SQLExpression(node.min())
  }

  /// Optional, because `MAX` of no rows is `NULL`.
  public func max() -> SQLExpression<Value.SQLNonOptional?> {
    SQLExpression(node.max())
  }

  /// `COALESCE` with one fallback. Chain calls for more, mixing values, columns and expressions:
  /// `name.coalesce(with: nick).coalesce(with: "x")` renders `COALESCE("name", "nick", 'x')`.
  ///
  /// One fallback per call is what lets them mix on every supported OS, and it means a call with
  /// no fallback, which SQLite rejects, can't be written. A non-optional fallback makes the result
  /// non-optional.
  public func coalesce(with fallback: Value) -> SQLExpression<Value> {
    coalescing(.literal(Value.sqlValue(fallback)))
  }

  /// `COALESCE` with a non-optional fallback, so the result is non-optional.
  public func coalesce<Wrapped>(with fallback: Wrapped) -> SQLExpression<Wrapped>
  where Value == Wrapped? {
    coalescing(.literal(Wrapped.sqlValue(fallback)))
  }

  /// `COALESCE` with a column or expression as the fallback.
  public func coalesce<E: SQLOperand>(with fallback: E) -> SQLExpression<Value>
  where E.Value == Value {
    coalescing(fallback.node)
  }

  /// `COALESCE` with a non-optional column or expression, so the result is non-optional.
  public func coalesce<Wrapped, E: SQLOperand>(with fallback: E) -> SQLExpression<Wrapped>
  where Value == Wrapped?, E.Value == Wrapped {
    coalescing(fallback.node)
  }

  /// Adds the fallback to an existing `COALESCE` rather than nesting one, since the result is the
  /// same either way.
  private func coalescing<Result>(_ fallback: Expression) -> SQLExpression<Result> {
    if case .functionCall(let call) = node.kind, call.name == .coalesce {
      return SQLExpression(
        .functionCall(
          SQLFunctionCall(name: .coalesce, arguments: call.arguments + [.expression(fallback)])))
    }

    return SQLExpression(node.coalesce(with: [fallback]))
  }
}

extension SQLOperand where Value: SQLText {
  public func lower() -> SQLExpression<Value> {
    SQLExpression(node.lower())
  }

  public func upper() -> SQLExpression<Value> {
    SQLExpression(node.upper())
  }
}

extension SQLOperand where Value == String {
  public func length() -> SQLExpression<Int> {
    SQLExpression(node.length())
  }
}

extension SQLOperand where Value == String? {
  public func length() -> SQLExpression<Int?> {
    SQLExpression(node.length())
  }
}

extension SQLOperand where Value == Data {
  /// The number of bytes.
  public func length() -> SQLExpression<Int> {
    SQLExpression(node.length())
  }
}

extension SQLOperand where Value == Data? {
  /// The number of bytes.
  public func length() -> SQLExpression<Int?> {
    SQLExpression(node.length())
  }
}

extension SQLOperand where Value: SQLNumeric {
  /// Optional, because `SUM` of no rows is `NULL`.
  public func sum() -> SQLExpression<Value.SQLNonOptional?> {
    SQLExpression(node.sum())
  }

  /// Optional, because `AVG` of no rows is `NULL`.
  public func avg() -> SQLExpression<Double?> {
    SQLExpression(node.avg())
  }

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

// Upper case, as the other SQL keywords of the query DSL are.
// swift-format-ignore: AlwaysUseLowerCamelCase
/// `COUNT(*)`, the number of rows. `column.count()` counts the rows where a column isn't `NULL`.
public func COUNT(_ star: (SQLStar, SQLStar) -> SQLStar) -> SQLExpression<Int> {
  SQLExpression(.functionCall(SQLFunctionCall(name: .count, arguments: [.star])))
}
