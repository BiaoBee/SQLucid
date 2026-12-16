//
//  SQLucidMacrosPlugin.swift
//  SQLucid
//
//  Created by Biao Luo on 23/04/2026.
//

import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct SQLucidMacrosPlugin: CompilerPlugin {
  let providingMacros: [Macro.Type] = [
    SchemaMacro.self,
    ColumnMacro.self,
  ]
}
