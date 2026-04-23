//
//  SQLMacrosPlugin.swift
//  SQL
//
//  Created by Biao Luo on 23/04/2026.
//

import Foundation
import SwiftCompilerPlugin
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public struct SchemaMacro: MemberMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let structDecl = declaration.as(StructDeclSyntax.self) else {
            throw MacroExpansionErrorMessage("@Schema can only be attached to a struct")
        }

        let options = try parseOptions(from: node)
        let tableName = options.name ?? structDecl.name.text.lowercased()
        let accessPrefix = accessModifierPrefix(from: structDecl.modifiers)
        let columns = try storedColumns(in: structDecl, context: context)
        let primaryKeyColumns = options.primaryKey.isEmpty
            ? columns.filter(\.isPrimaryKey).map(\.columnName)
            : options.primaryKey

        let columnMembers = columns.map { column -> DeclSyntax in
            let columnType = column.isOptional ? column.wrappedType : column.type
            let defaultSuffix = column.defaultExpression.map { ".default(\($0))" } ?? ""
            let uniqueSuffix = column.isUnique ? ".unique()" : ""
            let nullableSuffix = column.isPrimaryKey
                ? ".notNull()"
                : (column.isNullable ? ".nullable()" : (column.isOptional ? "" : ".notNull()"))
            return DeclSyntax(
                stringLiteral: "\(accessPrefix)static let \(column.propertyName) = Column<\(columnType)>(name: \(swiftStringLiteral(column.columnName)))\(nullableSuffix)\(uniqueSuffix)\(defaultSuffix)"
            )
        }

        let schemaColumns = columns.map(\.propertyName).joined(separator: ", ")
        let primaryKey = primaryKeyColumns.map(swiftStringLiteral).joined(separator: ", ")

        let schemaMember = DeclSyntax(
            stringLiteral: "\(accessPrefix)static let schema = TableSchema(name: \(swiftStringLiteral(tableName)), columns: [\(schemaColumns)], primaryKey: [\(primaryKey)], ifNotExists: \(options.ifNotExists ? "true" : "false"))"
        )

        return columnMembers + [schemaMember]
    }

    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        try expansion(of: node, providingMembersOf: declaration, in: context)
    }
}

public struct PrimaryKeyMacro: PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        []
    }
}

public struct ColumnMacro: PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        []
    }
}

public struct UniqueMacro: PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        []
    }
}

public struct NullableMacro: PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        []
    }
}

public struct DefaultMacro: PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        []
    }
}

@main
struct SQLMacrosPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        SchemaMacro.self,
        ColumnMacro.self,
        PrimaryKeyMacro.self,
        UniqueMacro.self,
        NullableMacro.self,
        DefaultMacro.self
    ]
}

private struct SchemaOptions {
    var name: String?
    var primaryKey: [String] = []
    var ifNotExists = false
}

private struct StoredColumn {
    let propertyName: String
    let columnName: String
    let type: String
    let wrappedType: String
    let isOptional: Bool
    let isNullable: Bool
    let isUnique: Bool
    let isPrimaryKey: Bool
    let defaultExpression: String?
    let included: Bool
}

private func parseOptions(from node: AttributeSyntax) throws -> SchemaOptions {
    var options = SchemaOptions()

    guard let arguments = node.arguments?.as(LabeledExprListSyntax.self) else {
        return options
    }

    for argument in arguments {
        switch argument.label?.text {
        case "name":
            guard let value = stringLiteralValue(argument.expression) else {
                throw MacroExpansionErrorMessage("@Schema name must be a string literal")
            }
            options.name = value
        case "primaryKey":
            guard let array = argument.expression.as(ArrayExprSyntax.self) else {
                throw MacroExpansionErrorMessage("@Schema primaryKey must be an array literal")
            }

            options.primaryKey = try array.elements.map { element in
                guard let value = stringLiteralValue(element.expression) else {
                    throw MacroExpansionErrorMessage("@Schema primaryKey elements must be string literals")
                }
                return value
            }
        case "ifNotExists":
            guard let literal = argument.expression.as(BooleanLiteralExprSyntax.self) else {
                throw MacroExpansionErrorMessage("@Schema ifNotExists must be a boolean literal")
            }

            options.ifNotExists = literal.literal.tokenKind == .keyword(.true)
        case nil:
            if options.name == nil, let value = stringLiteralValue(argument.expression) {
                options.name = value
            }
        default:
            continue
        }
    }

    return options
}

private func storedColumns(
    in structDecl: StructDeclSyntax,
    context: some MacroExpansionContext
) throws -> [StoredColumn] {
    var columns: [StoredColumn] = []
    var seenColumnNames = Set<String>()

    for member in structDecl.memberBlock.members {
        guard let variable = member.decl.as(VariableDeclSyntax.self) else {
            continue
        }

        if variable.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) }) {
            continue
        }

        for binding in variable.bindings {
            guard binding.accessorBlock == nil else {
                continue
            }

            guard let identifier = binding.pattern.as(IdentifierPatternSyntax.self) else {
                continue
            }

            guard let typeAnnotation = binding.typeAnnotation else {
                throw MacroExpansionErrorMessage("@Schema properties must declare a type")
            }

            let (typeName, isOptional) = unwrappedType(from: typeAnnotation.type)
            let attributes = variable.attributes.compactMap { $0.as(AttributeSyntax.self) }
            let attributeFlags = attributeFlags(from: attributes)

            guard attributeFlags.included else {
                continue
            }

            if attributeFlags.isPrimaryKey && attributeFlags.isNullable {
                throw macroError(
                    "@Column cannot be both primaryKey and nullable",
                    at: attributeFlags.sourceNode ?? Syntax(variable),
                    context: context
                )
            }

            if let defaultExpression = attributeFlags.defaultExpression {
                try validateDefaultExpression(
                    defaultExpression,
                    for: typeName,
                    isOptional: isOptional,
                    sourceNode: attributeFlags.sourceNode ?? Syntax(variable),
                    context: context
                )
            }

            let columnName = attributeFlags.explicitName ?? identifier.identifier.text
            if !seenColumnNames.insert(columnName).inserted {
                throw macroError(
                    "duplicate column name '\(columnName)'",
                    at: attributeFlags.sourceNode ?? Syntax(variable),
                    context: context
                )
            }

            columns.append(
                StoredColumn(
                    propertyName: identifier.identifier.text,
                    columnName: columnName,
                    type: typeName,
                    wrappedType: typeName,
                    isOptional: isOptional,
                    isNullable: attributeFlags.isNullable,
                    isUnique: attributeFlags.isUnique,
                    isPrimaryKey: attributeFlags.isPrimaryKey,
                    defaultExpression: attributeFlags.defaultExpression,
                    included: attributeFlags.included
                )
            )
        }
    }

    return columns
}

private func unwrappedType(from type: TypeSyntax) -> (String, Bool) {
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

private func accessModifierPrefix(from modifiers: DeclModifierListSyntax) -> String {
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

private struct AttributeFlags {
    var included = false
    var explicitName: String?
    var isNullable = false
    var isUnique = false
    var isPrimaryKey = false
    var defaultExpression: String?
    var sourceNode: Syntax?
}

private func attributeFlags(from attributes: [AttributeSyntax]) -> AttributeFlags {
    var flags = AttributeFlags()

    for attribute in attributes {
        let name = attribute.attributeName.trimmedDescription

        switch name {
        case "Column":
            flags.included = true
            flags.sourceNode = Syntax(attribute)
            if let arguments = attribute.arguments?.as(LabeledExprListSyntax.self) {
                for argument in arguments {
                    switch argument.label?.text {
                    case "name":
                        flags.explicitName = stringLiteralValue(argument.expression)
                    case "default":
                        flags.defaultExpression = argument.expression.trimmedDescription
                    case nil:
                        applyColumnFlag(argument.expression, to: &flags)
                    default:
                        continue
                    }
                }
            }
        case "Nullable":
            flags.included = true
            flags.isNullable = true
            flags.sourceNode = Syntax(attribute)
        case "Unique":
            flags.included = true
            flags.isUnique = true
            flags.sourceNode = Syntax(attribute)
        case "PrimaryKey":
            flags.included = true
            flags.isPrimaryKey = true
            flags.sourceNode = Syntax(attribute)
        case "Default":
            flags.included = true
            flags.sourceNode = Syntax(attribute)
            if let arguments = attribute.arguments?.as(LabeledExprListSyntax.self),
               let first = arguments.first {
                flags.defaultExpression = first.expression.trimmedDescription
            } else if let rawArguments = attribute.arguments {
                flags.defaultExpression = rawArguments.trimmedDescription.trimmingCharacters(in: .init(charactersIn: "()"))
            }
        default:
            continue
        }
    }

    return flags
}

private func applyColumnFlag(_ expression: ExprSyntax, to flags: inout AttributeFlags) {
    guard let flag = columnFlagName(from: expression) else {
        return
    }

    switch flag {
    case "primaryKey":
        flags.isPrimaryKey = true
    case "unique":
        flags.isUnique = true
    case "nullable":
        flags.isNullable = true
    default:
        break
    }
}

private func columnFlagName(from expression: ExprSyntax) -> String? {
    if let member = expression.as(MemberAccessExprSyntax.self) {
        return member.declName.baseName.text
    }

    if let decl = expression.as(DeclReferenceExprSyntax.self) {
        return decl.baseName.text
    }

    return nil
}

private struct MacroErrorMessage: DiagnosticMessage {
    let message: String

    var diagnosticID: MessageID {
        MessageID(domain: "SQLMacros", id: message)
    }

    var severity: DiagnosticSeverity { .error }
}

private func macroError(
    _ message: String,
    at node: Syntax,
    context: some MacroExpansionContext
) -> MacroExpansionErrorMessage {
    context.diagnose(Diagnostic(node: node, message: MacroErrorMessage(message: message)))
    return MacroExpansionErrorMessage(message)
}

private func validateDefaultExpression(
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

private func normalizedTypeName(_ typeName: String) -> String {
    typeName
        .replacingOccurrences(of: "Swift.", with: "")
        .trimmingCharacters(in: .whitespacesAndNewlines)
}

private func isIntegerLiteral(_ expression: String) -> Bool {
    let pattern = #"^[+-]?\d+$"#
    return expression.range(of: pattern, options: .regularExpression) != nil
}

private func isDoubleLiteral(_ expression: String) -> Bool {
    let integerPattern = #"^[+-]?\d+(\.\d+)?([eE][+-]?\d+)?$"#
    return expression.range(of: integerPattern, options: .regularExpression) != nil
}

private func boolLiteralValue(_ expression: ExprSyntax) -> Bool? {
    guard let literal = expression.as(BooleanLiteralExprSyntax.self) else {
        return nil
    }

    return literal.literal.tokenKind == .keyword(.true)
}

private func stringLiteralValue(_ expression: ExprSyntax) -> String? {
    guard let literal = expression.as(StringLiteralExprSyntax.self) else {
        return nil
    }

    return literal.segments.compactMap { segment in
        segment.as(StringSegmentSyntax.self)?.content.text
    }.joined()
}

private func swiftStringLiteral(_ value: String) -> String {
    let escaped = value
        .replacingOccurrences(of: "\\", with: "\\\\")
        .replacingOccurrences(of: "\"", with: "\\\"")
        .replacingOccurrences(of: "\n", with: "\\n")
        .replacingOccurrences(of: "\r", with: "\\r")
        .replacingOccurrences(of: "\t", with: "\\t")

    return "\"\(escaped)\""
}
