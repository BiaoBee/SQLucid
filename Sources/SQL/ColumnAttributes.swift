//
//  ColumnAttributes.swift
//  SQL
//
//  Created by Biao Luo on 23/04/2026.
//

public enum ColumnFlag: Sendable, Equatable {
    case primaryKey
    case unique
    case nullable
}

@attached(peer, names: arbitrary)
public macro Column(
    name: String? = nil,
    _ flags: ColumnFlag...,
    `default`: Any? = nil
) = #externalMacro(module: "SQLMacrosPlugin", type: "ColumnMacro")

@attached(peer, names: arbitrary)
public macro PrimaryKey() = #externalMacro(module: "SQLMacrosPlugin", type: "PrimaryKeyMacro")

@attached(peer, names: arbitrary)
public macro Unique() = #externalMacro(module: "SQLMacrosPlugin", type: "UniqueMacro")

@attached(peer, names: arbitrary)
public macro Nullable() = #externalMacro(module: "SQLMacrosPlugin", type: "NullableMacro")

@attached(peer, names: arbitrary)
public macro Default(_ value: Any) = #externalMacro(module: "SQLMacrosPlugin", type: "DefaultMacro")
