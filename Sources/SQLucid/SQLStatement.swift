//
//  SQLStatement.swift
//  SQLucid
//

import Foundation

/// SQL with `?` placeholders and the values to bind to them, in order, as `SQLRenderer.render`
/// returns it. Prepare `sql` once and bind each argument, such as with `sqlite3_bind_int64` for
/// `.integer`. The SQL doesn't change with the values, so a prepared statement can be reused.
public struct SQLStatement: Sendable, Equatable {
  /// A value as SQLite stores it. `Bool` is already `0` or `1`, and `Date` is already ISO 8601
  /// text, as an inline literal writes them, so binding needs no choices of its own.
  public enum Argument: Sendable, Equatable {
    case integer(Int64)
    case real(Double)
    case text(String)
    case blob(Data)
    case null
  }

  public let sql: String
  /// One argument per `?` in `sql`, in the order they appear.
  public let arguments: [Argument]

  public init(sql: String, arguments: [Argument] = []) {
    self.sql = sql
    self.arguments = arguments
  }
}

extension SQLStatement.Argument {
  /// An `Int` as an integer.
  public static func integer(_ value: Int) -> SQLStatement.Argument {
    .integer(Int64(value))
  }

  /// Throws `SQLRenderError.notANumber` on NaN, which SQLite binds as `NULL`, and
  /// `SQLRenderError.dateOutOfRange` on a date that `timestampText` can't write.
  init(_ value: SQLValue) throws {
    switch value {
    case .integer(let value):
      self = .integer(value)
    case .double(let value):
      guard !value.isNaN else { throw SQLRenderError.notANumber }
      self = .real(value)
    case .text(let value):
      self = .text(value)
    case .boolean(let value):
      self = .integer(value ? 1 : 0)
    case .timestamp(let value):
      self = try .text(timestampText(value))
    case .blob(let value):
      self = .blob(value)
    case .null:
      self = .null
    }
  }
}

/// The seconds since 1970 of the first and last milliseconds of years 1 to 9999, as
/// `ISO8601DateFormatter` writes them. The first is `Date.distantPast`: the formatter uses the
/// Julian calendar before 1582. The last isn't the start of 10000, which the half millisecond
/// before it rounds up to.
private let writableSeconds = -62_135_769_600.0...253_402_300_799.999

/// A date as ISO 8601 text with milliseconds, in UTC, so dates sort and compare as text. Throws
/// outside years 1 to 9999, where they wouldn't, and on NaN, which the formatter writes as empty
/// text, or as 1970 on iOS 17.
func timestampText(_ date: Date) throws -> String {
  guard writableSeconds.contains(date.timeIntervalSince1970) else {
    throw SQLRenderError.dateOutOfRange
  }
  let formatter = ISO8601DateFormatter()
  formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
  return formatter.string(from: date)
}
