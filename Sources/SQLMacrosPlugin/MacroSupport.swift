//
//  MacroSupport.swift
//  SQL
//
//  Created by Biao Luo on 23/04/2026.
//

import Foundation
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxMacros

func unwrappedType(from type: TypeSyntax) -> (String, Bool) {
  let trimmed = type.trimmedDescription

  if trimmed.hasSuffix("?") || trimmed.hasSuffix("!") {
    return (String(trimmed.dropLast()), true)
  }

  if trimmed.hasPrefix("Optional<"), trimmed.hasSuffix(">") {
    let inner = trimmed.dropFirst("Optional<".count).dropLast()
    return (String(inner), true)
  }

  return (trimmed, false)
}

func accessModifierPrefix(from modifiers: DeclModifierListSyntax) -> String {
  for modifier in modifiers {
    switch modifier.name.text {
    case "public", "internal", "package", "private", "fileprivate", "open":
      return "\(modifier.name.text) "
    default:
      continue
    }
  }

  return ""
}

struct MacroErrorMessage: DiagnosticMessage {
  let message: String

  var diagnosticID: MessageID {
    MessageID(domain: "SQLMacros", id: message)
  }

  var severity: DiagnosticSeverity { .error }
}

func macroError(
  _ message: String,
  at node: Syntax,
  context: some MacroExpansionContext
) -> MacroExpansionErrorMessage {
  context.diagnose(Diagnostic(node: node, message: MacroErrorMessage(message: message)))
  return MacroExpansionErrorMessage(message)
}

func validateDefaultExpression(
  _ expression: String,
  for typeName: String,
  isOptional: Bool,
  sourceNode: Syntax,
  context: some MacroExpansionContext
) throws {
  let normalizedType = normalizedTypeName(typeName)

  if expression == "nil" {
    guard isOptional else {
      throw macroError(
        "default nil is only valid for optional properties",
        at: sourceNode,
        context: context
      )
    }
    return
  }

  switch normalizedType {
  case "String":
    guard expression.hasPrefix("\"") || expression.hasPrefix("#\"") else {
      throw macroError(
        "default for String must be a string literal",
        at: sourceNode,
        context: context
      )
    }
  case "Bool":
    guard expression == "true" || expression == "false" else {
      throw macroError(
        "default for Bool must be true or false",
        at: sourceNode,
        context: context
      )
    }
  case "Int":
    guard isIntegerLiteral(expression) else {
      throw macroError(
        "default for Int must be an integer literal",
        at: sourceNode,
        context: context
      )
    }
  case "Double":
    guard isDoubleLiteral(expression) else {
      throw macroError(
        "default for Double must be a numeric literal",
        at: sourceNode,
        context: context
      )
    }
  default:
    break
  }
}

func normalizedTypeName(_ typeName: String) -> String {
  typeName
    .replacingOccurrences(of: "Swift.", with: "")
    .trimmingCharacters(in: .whitespacesAndNewlines)
}

func isIntegerLiteral(_ expression: String) -> Bool {
  let pattern = #"^[+-]?\d+$"#
  return expression.range(of: pattern, options: .regularExpression) != nil
}

func isDoubleLiteral(_ expression: String) -> Bool {
  let integerPattern = #"^[+-]?\d+(\.\d+)?([eE][+-]?\d+)?$"#
  return expression.range(of: integerPattern, options: .regularExpression) != nil
}

func boolLiteralValue(_ expression: ExprSyntax) -> Bool? {
  guard let literal = expression.as(BooleanLiteralExprSyntax.self) else {
    return nil
  }

  return literal.literal.tokenKind == .keyword(.true)
}

func stringLiteralValue(_ expression: ExprSyntax) -> String? {
  guard let literal = expression.as(StringLiteralExprSyntax.self) else {
    return nil
  }

  return literal.segments.compactMap { segment in
    segment.as(StringSegmentSyntax.self)?.content.text
  }.joined()
}

func swiftStringLiteral(_ value: String) -> String {
  let escaped =
    value
    .replacingOccurrences(of: "\\", with: "\\\\")
    .replacingOccurrences(of: "\"", with: "\\\"")
    .replacingOccurrences(of: "\n", with: "\\n")
    .replacingOccurrences(of: "\r", with: "\\r")
    .replacingOccurrences(of: "\t", with: "\\t")

  return "\"\(escaped)\""
}
