//
//  MacroSupport.swift
//  SQL
//
//  Created by Biao Luo on 23/04/2026.
//

import Foundation
import SwiftDiagnostics
import SwiftParser
import SwiftSyntax
import SwiftSyntaxMacros

extension AttributeSyntax {
  /// The attribute's name without any module qualifier, so `@SQL.Column` reads as `Column`.
  var baseName: String {
    attributeName.as(MemberTypeSyntax.self)?.name.text ?? attributeName.trimmedDescription
  }
}

extension VariableDeclSyntax {
  var isStatic: Bool {
    modifiers.contains { $0.name.tokenKind == .keyword(.static) }
  }
}

extension PatternBindingSyntax {
  /// True for `get`/`set` accessors. Observers such as `didSet` still have stored backing.
  var isComputed: Bool {
    guard let accessorBlock else {
      return false
    }

    switch accessorBlock.accessors {
    case .getter:
      return true
    case .accessors(let accessors):
      return accessors.contains { accessor in
        accessor.accessorSpecifier.tokenKind != .keyword(.willSet)
          && accessor.accessorSpecifier.tokenKind != .keyword(.didSet)
      }
    }
  }
}

func unwrappedType(from type: TypeSyntax) -> (String, Bool) {
  if let optional = type.as(OptionalTypeSyntax.self) {
    return (optional.wrappedType.trimmedDescription, true)
  }

  if let optional = type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) {
    return (optional.wrappedType.trimmedDescription, true)
  }

  var genericClause: GenericArgumentClauseSyntax?
  if let identifier = type.as(IdentifierTypeSyntax.self), identifier.name.text == "Optional" {
    genericClause = identifier.genericArgumentClause
  } else if let member = type.as(MemberTypeSyntax.self),
    member.baseType.trimmedDescription == "Swift",
    member.name.text == "Optional"
  {
    genericClause = member.genericArgumentClause
  }

  if let argument = genericClause?.arguments.first {
    return (argument.argument.trimmedDescription, true)
  }

  return (type.trimmedDescription, false)
}

/// Rejects the type spellings that can never be a column, so the user gets this message rather
/// than errors about generated code. Named types are left for the compiler to check against
/// `SQLRepresentable`, because the macro cannot see their conformances.
func validateColumnType(_ typeName: String, at node: Syntax) throws {
  if typeName.hasSuffix("?") || typeName.hasSuffix("!") || typeName.hasPrefix("Optional<")
    || typeName.hasPrefix("Swift.Optional<")
  {
    throw macroError("@Column does not support nested optional types", at: node)
  }

  if typeName.hasPrefix("[") || typeName.hasPrefix("(") {
    throw macroError(
      "@Column does not support type '\(typeName)': column types must conform to SQLRepresentable",
      at: node
    )
  }
}

/// The access level for generated members. A `private` struct gets `fileprivate` members: as
/// `private` they would be visible only inside the struct, not to the rest of the file.
func accessModifierPrefix(from modifiers: DeclModifierListSyntax) -> String {
  for modifier in modifiers {
    switch modifier.name.text {
    case "private":
      return "fileprivate "
    case "public", "internal", "package", "fileprivate", "open":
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

func macroError(_ message: String, at node: Syntax) -> DiagnosticsError {
  DiagnosticsError(
    diagnostics: [Diagnostic(node: node, message: MacroErrorMessage(message: message))]
  )
}

func validateDefaultExpression(
  _ expression: String,
  for typeName: String,
  isOptional: Bool,
  sourceNode: Syntax
) throws {
  let normalizedType = normalizedTypeName(typeName)

  if expression == "nil" {
    guard isOptional else {
      throw macroError("default nil is only valid for optional properties", at: sourceNode)
    }
    return
  }

  switch normalizedType {
  case "String":
    guard expression.hasPrefix("\"") || expression.hasPrefix("#\"") else {
      throw macroError("default for String must be a string literal", at: sourceNode)
    }
  case "Bool":
    guard expression == "true" || expression == "false" else {
      throw macroError("default for Bool must be true or false", at: sourceNode)
    }
  case "Int":
    guard isIntegerLiteral(expression) else {
      throw macroError("default for Int must be an integer literal", at: sourceNode)
    }
  case "Double":
    guard isDoubleLiteral(expression) else {
      throw macroError("default for Double must be a numeric literal", at: sourceNode)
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

/// The literal's value, or nil if it isn't a plain string literal (for example, if it has
/// interpolation).
func stringLiteralValue(_ expression: ExprSyntax) -> String? {
  expression.as(StringLiteralExprSyntax.self)?.representedLiteralValue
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
