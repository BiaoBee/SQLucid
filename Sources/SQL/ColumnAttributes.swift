//
//  ColumnAttributes.swift
//  SQL
//
//  Created by Biao Luo on 23/04/2026.
//

public enum ColumnFlag: Sendable, Equatable {
  case primaryKey
  case unique

  /// Nullability comes from the property's type, so this flag is gone.
  @available(*, unavailable, message: "make the property optional instead, such as 'let age: Int?'")
  case nullable
}

@attached(peer, names: arbitrary)
public macro Column(
  name: String? = nil,
  _ flags: ColumnFlag...,
  `default`: Any? = nil
) = #externalMacro(module: "SQLMacrosPlugin", type: "ColumnMacro")
