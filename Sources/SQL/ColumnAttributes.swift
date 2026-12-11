//
//  ColumnAttributes.swift
//  SQL
//
//  Created by Biao Luo on 23/04/2026.
//

/// A constraint on a `@Column` property: `@Column(.primaryKey)` or `@Column(.unique)`. Whether a
/// column is nullable comes from its property's type.
public enum ColumnFlag: Sendable, Equatable {
  case primaryKey
  case unique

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
@attached(peer, names: arbitrary)
public macro Column(
  name: String? = nil,
  _ flags: ColumnFlag...,
  `default`: Any? = nil
) = #externalMacro(module: "SQLMacrosPlugin", type: "ColumnMacro")
