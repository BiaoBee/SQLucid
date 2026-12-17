//
//  MacroSupport.swift
//  SQLucid
//
//  Created by Biao Luo on 23/04/2026.
//

import Foundation
import SwiftDiagnostics
import SwiftParser
import SwiftSyntax
import SwiftSyntaxMacros

extension AttributeSyntax {
  /// The attribute's name without any module qualifier, so `@SQLucid.Column` reads as `Column`.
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
    MessageID(domain: "SQLucidMacros", id: message)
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
  case "Int", "Int64":
    guard isIntegerLiteral(expression) else {
      throw macroError("default for \(normalizedType) must be an integer literal", at: sourceNode)
    }
  case "Double":
    guard isDoubleLiteral(expression) else {
      throw macroError("default for Double must be a numeric literal", at: sourceNode)
    }
  case "Date", "Foundation.Date":
    try validateFixedDate(expression, at: sourceNode)
  default:
    // The macro can't see through a type alias, but it can see a default that makes a `Date`.
    if startsWithDate(expression) {
      try validateFixedDate(expression, at: sourceNode)
    }
  }
}

/// Whether the expression starts with `Date` or `Foundation.Date`, such as `Date.now`. Read from
/// its tokens, since a regular expression's `\b` doesn't match there on every platform.
private func startsWithDate(_ expression: String) -> Bool {
  var parser = Parser(expression)
  let tokens = ExprSyntax.parse(from: &parser).tokens(viewMode: .sourceAccurate).map(\.text)
  let name =
    tokens.first == "Foundation" && tokens.dropFirst().first == "."
    ? tokens.dropFirst(2) : tokens[...]
  return name.first == "Date" && name.dropFirst().first.map { $0 == "." || $0 == "(" } ?? true
}

/// A default is evaluated once, when the schema is made, and is written into `CREATE TABLE`. So
/// `Date()` would give each row the time the app made the schema, not the time of its insert.
private func validateFixedDate(_ expression: String, at node: Syntax) throws {
  var parser = Parser(expression)
  guard isFixedDate(ExprSyntax.parse(from: &parser)) else {
    throw macroError(
      "default for Date must be a fixed date, such as Date(timeIntervalSince1970: 0): for the current time, set the column in each insert",
      at: node
    )
  }
}

/// True for `Date.distantPast`, `Date.distantFuture`, and a `Date` made from a literal interval
/// since 1970 or since the reference date.
private func isFixedDate(_ expression: ExprSyntax) -> Bool {
  let dateNames = ["Date", "Foundation.Date"]

  if let member = expression.as(MemberAccessExprSyntax.self), let base = member.base {
    return dateNames.contains(base.trimmedDescription)
      && ["distantPast", "distantFuture"].contains(member.declName.baseName.text)
  }

  guard let call = expression.as(FunctionCallExprSyntax.self),
    call.arguments.count == 1, let argument = call.arguments.first,
    let label = argument.label?.text,
    ["timeIntervalSince1970", "timeIntervalSinceReferenceDate"].contains(label)
  else {
    return false
  }

  let initializers = dateNames + dateNames.map { "\($0).init" }
  guard initializers.contains(call.calledExpression.trimmedDescription) else {
    return false
  }

  var value = argument.expression
  if let signed = value.as(PrefixOperatorExprSyntax.self),
    ["+", "-"].contains(signed.operator.text)
  {
    value = signed.expression
  }
  return value.is(IntegerLiteralExprSyntax.self) || value.is(FloatLiteralExprSyntax.self)
}

func normalizedTypeName(_ typeName: String) -> String {
  typeName
    .replacingOccurrences(of: "Swift.", with: "")
    .trimmingCharacters(in: .whitespacesAndNewlines)
}

/// True for an integer literal in any form Swift takes, such as `-1`, `1_000` or `0xFF`.
func isIntegerLiteral(_ expression: String) -> Bool {
  signedLiteral(expression)?.is(IntegerLiteralExprSyntax.self) == true
}

/// True for an integer or floating-point literal, such as `1`, `-2.5`, `1e-3` or `1_000.5`.
func isDoubleLiteral(_ expression: String) -> Bool {
  guard let literal = signedLiteral(expression) else { return false }
  return literal.is(IntegerLiteralExprSyntax.self) || literal.is(FloatLiteralExprSyntax.self)
}

/// The expression without a leading `+` or `-`, if that is all there is to it.
private func signedLiteral(_ expression: String) -> ExprSyntax? {
  var parser = Parser(expression)
  var value = ExprSyntax.parse(from: &parser)
  guard !value.hasError, value.trimmedDescription == expression else { return nil }
  if let signed = value.as(PrefixOperatorExprSyntax.self),
    ["+", "-"].contains(signed.operator.text)
  {
    value = signed.expression
  }
  return value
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
  // `.literal`, since a quote followed by a combining mark is one `Character` and wouldn't match.
  let escaped =
    value
    .replacingOccurrences(of: "\\", with: "\\\\", options: .literal)
    .replacingOccurrences(of: "\"", with: "\\\"", options: .literal)
    .replacingOccurrences(of: "\n", with: "\\n", options: .literal)
    .replacingOccurrences(of: "\r", with: "\\r", options: .literal)
    .replacingOccurrences(of: "\t", with: "\\t", options: .literal)

  return "\"\(escaped)\""
}
