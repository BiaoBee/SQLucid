//
//  ColumnMacro.swift
//  SQLucid
//
//  Created by Biao Luo on 23/04/2026.
//

import SwiftSyntax
import SwiftSyntaxMacros

/// `@Column` generates nothing itself: `@Schema` reads it. This expansion only rejects the
/// placements `@Schema` would otherwise silently ignore.
public struct ColumnMacro: PeerMacro {
  public static func expansion(
    of node: AttributeSyntax,
    providingPeersOf declaration: some DeclSyntaxProtocol,
    in context: some MacroExpansionContext
  ) throws -> [DeclSyntax] {
    guard let variable = declaration.as(VariableDeclSyntax.self) else {
      throw macroError("@Column can only be applied to a stored property", at: Syntax(node))
    }

    guard isInsideSchema(context) else {
      throw macroError("@Column can only be used inside a @Schema struct", at: Syntax(node))
    }

    if variable.isStatic {
      throw macroError("@Column cannot be applied to a static property", at: Syntax(node))
    }

    for binding in variable.bindings {
      if binding.isComputed {
        throw macroError("@Column cannot be applied to a computed property", at: Syntax(node))
      }

      if !binding.pattern.is(IdentifierPatternSyntax.self) {
        throw macroError("@Column requires a single named property", at: Syntax(node))
      }
    }

    return []
  }

  private static func isInsideSchema(_ context: some MacroExpansionContext) -> Bool {
    guard let enclosing = context.lexicalContext.first?.asProtocol(WithAttributesSyntax.self) else {
      return false
    }

    return enclosing.attributes.contains { element in
      element.as(AttributeSyntax.self)?.baseName == "Schema"
    }
  }
}
