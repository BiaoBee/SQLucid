//
//  SQLRepresentable.swift
//  SQLucid
//
//  Created by Biao Luo on 18/04/2026.
//

import Foundation

/// The kind of value a column stores, which decides its SQLite type in `CREATE TABLE`.
public enum SQLType: Sendable {
  case integer
  case double
  case text
  case boolean
  case timestamp
  case blob
}

extension SQLType {
  var sqliteTypeName: String {
    switch self {
    case .integer: "INTEGER"
    case .double: "REAL"
    case .text: "TEXT"
    case .boolean: "INTEGER"
    case .timestamp: "TEXT"
    case .blob: "BLOB"
    }
  }
}

/// A Swift type that can be stored in a column. `Int`, `Double`, `String`, `Bool`, `Date`, `Data`
/// and their optionals conform. A custom type conforms by naming how it is stored:
///
/// ```swift
/// enum Role: String, SQLRepresentable, Sendable {
///   case admin, member
///   static let sqlType: SQLType = .text
///   static func sqlValue(_ value: Role) -> SQLValue { .text(value.rawValue) }
/// }
/// ```
///
/// It inherits `SendableMetatype`, so a conformance is never isolated to an actor: the renderer
/// uses it from any thread. In a module with MainActor default isolation, a conformance written in
/// an extension needs `nonisolated`, as in `nonisolated extension Role: SQLRepresentable { … }`.
public protocol SQLRepresentable: SendableMetatype {
  /// The type without its optional: `Int` for both `Int` and `Int?`. Comparisons, ranges and
  /// lists use it, so a `NULL` can only be written where it means something, and aggregates use
  /// it to return `Int?`, because they are `NULL` when there are no rows.
  ///
  /// Only `Optional` should set this. Every other type gets the default, `Self`: setting it to
  /// another type would let the two compare with each other.
  associatedtype SQLNonOptional: SQLRepresentable & Sendable = Self

  static var sqlType: SQLType { get }
  static func sqlValue(_ value: Self) -> SQLValue
}

/// Lets a column tell whether its type is optional, which makes it nullable.
protocol OptionalType {}

extension Optional: OptionalType {}

/// An optional is the nullable form of its wrapped type, and `nil` is `NULL`.
extension Optional: SQLRepresentable where Wrapped: SQLRepresentable {
  public typealias SQLNonOptional = Wrapped.SQLNonOptional

  public static var sqlType: SQLType { Wrapped.sqlType }

  public static func sqlValue(_ value: Wrapped?) -> SQLValue {
    value.map(Wrapped.sqlValue) ?? .null
  }
}

/// A numeric type, or its optional. SQL compares the numeric types by value with each other, as
/// SQLite compares an `INTEGER` with a `REAL`, so `age.avg() > age` compiles, comparing a
/// `Double?` with an `Int`. The numeric functions such as `sum` and `abs` are defined on it.
public protocol SQLNumeric: SQLRepresentable & Sendable {}

/// A text type, or its optional. The text functions such as `lower` and `like` are defined on it.
public protocol SQLText: SQLRepresentable & Sendable {}

/// An integer type: `Int` or `Int64`, without its optional. `%` and `asDouble()` take one.
public protocol SQLInteger: SQLNumeric {}

extension Int: SQLRepresentable {
  public static let sqlType: SQLType = .integer
  public static func sqlValue(_ value: Int) -> SQLValue { .integer(Int64(value)) }
}

/// For values that need 64 bits on every platform, such as large ids and millisecond timestamps:
/// `Int` is 32 bits on watchOS's arm64_32.
extension Int64: SQLRepresentable {
  public static let sqlType: SQLType = .integer
  public static func sqlValue(_ value: Int64) -> SQLValue { .integer(value) }
}

extension Double: SQLRepresentable {
  public static let sqlType: SQLType = .double
  public static func sqlValue(_ value: Double) -> SQLValue { .double(value) }
}

extension String: SQLRepresentable {
  public static let sqlType: SQLType = .text
  public static func sqlValue(_ value: String) -> SQLValue { .text(value) }
}

extension Bool: SQLRepresentable {
  public static let sqlType: SQLType = .boolean
  public static func sqlValue(_ value: Bool) -> SQLValue { .boolean(value) }
}

extension Date: SQLRepresentable {
  public static let sqlType: SQLType = .timestamp
  public static func sqlValue(_ value: Date) -> SQLValue { .timestamp(value) }
}

extension Data: SQLRepresentable {
  public static let sqlType: SQLType = .blob
  public static func sqlValue(_ value: Data) -> SQLValue { .blob(value) }
}

extension Int: SQLNumeric {}
extension Int64: SQLNumeric {}
extension Int: SQLInteger {}
extension Int64: SQLInteger {}
extension Double: SQLNumeric {}
extension Optional: SQLNumeric where Wrapped: SQLNumeric {}

extension String: SQLText {}
extension Optional: SQLText where Wrapped: SQLText {}
