//
//  ColumnAttributes.swift
//  SQLucid
//
//  Created by Biao Luo on 23/04/2026.
//

/// A constraint on a `@Column` property, such as `@Column(.primaryKey)` or `@Column(.unique)`.
/// Whether a column is nullable comes from its property's type.
public enum ColumnFlag: Sendable, Equatable {
  case primaryKey
  case unique
  /// Never gives a new row the id of a deleted one: `@Column(.primaryKey, .autoIncrement)`. It needs
  /// an `Int` that is the table's only primary key. Without it, SQLite already generates the id of
  /// a row inserted without one, but can reuse the id of a deleted row.
  case autoIncrement

  /// Nullability comes from the property's type, so this flag is gone.
  @available(*, unavailable, message: "make the property optional instead, such as 'let age: Int?'")
  case nullable
}

/// Marks a property of a `@Schema` type as a column. Properties without it aren't stored.
///
/// ```swift
/// @Column(.primaryKey) let id: Int
/// @Column(name: "isbn_code", .unique) let isbn: String
/// @Column(default: true) let active: Bool
/// @Column let age: Int?   // nullable, since the type is optional
/// ```
///
/// `name:` overrides the SQL column name, which is otherwise the property's name.
///
/// `default:` is written into `CREATE TABLE`, so a `Date` takes only a fixed one, such as
/// `Date(timeIntervalSince1970: 0)` or `Date.distantPast`. For the current time, set the column in
/// each insert.
///
/// `references:` makes the column a foreign key to another table, or to its own:
///
/// ```swift
/// @Column(name: "user_id", references: User.self, onDelete: .cascade) let userId: Int
/// @Column(references: Country.self, column: "code") let country: String?
/// ```
///
/// `column:` is the name of the referenced property, checked at compile time along with its type.
/// It must be a primary key or `UNIQUE`. SQLite enforces foreign keys only on connections that have
/// run `PRAGMA foreign_keys = ON`.
@attached(peer, names: arbitrary)
public macro Column(
  name: String? = nil,
  _ flags: ColumnFlag...,
  `default`: Any? = nil,
  references: (any SQLTable.Type)? = nil,
  column: String = "id",
  onDelete: ForeignKeyAction? = nil,
  onUpdate: ForeignKeyAction? = nil
) = #externalMacro(module: "SQLucidMacrosPlugin", type: "ColumnMacro")
