//
//  SchemaMacro.swift
//  SQL
//
//  Created by Biao Luo on 23/04/2026.
//

@attached(member, names: arbitrary)
@attached(extension, conformances: SQLTable, SQLWritableTable)
public macro Schema(
  name: String? = nil,
  primaryKey: [String] = [],
  ifNotExists: Bool = false
) = #externalMacro(module: "SQLMacrosPlugin", type: "SchemaMacro")
