//
//  ColumnMacro.swift
//  SQL
//
//  Created by Biao Luo on 23/04/2026.
//

import SwiftSyntax
import SwiftSyntaxMacros

public struct ColumnMacro: PeerMacro {
  public static func expansion(
    of node: AttributeSyntax,
    providingPeersOf declaration: some DeclSyntaxProtocol,
    in context: some MacroExpansionContext
  ) throws -> [DeclSyntax] {
    []
  }
}
