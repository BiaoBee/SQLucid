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
