import Foundation
import SwiftCompilerPlugin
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
        let columns = try storedColumns(in: structDecl)

        let columnMembers = columns.map { column -> DeclSyntax in
            let notNullSuffix = column.isOptional ? "" : ".notNull()"
            return DeclSyntax(
                stringLiteral: "\(accessPrefix)static let \(column.name) = Column<\(column.type)>(name: \(swiftStringLiteral(column.name)))\(notNullSuffix)"
            )
        }

        let schemaColumns = columns.map(\.name).joined(separator: ", ")
        let primaryKey = options.primaryKey.map(swiftStringLiteral).joined(separator: ", ")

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

@main
struct SQLMacrosPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        SchemaMacro.self
    ]
}

private struct SchemaOptions {
    var name: String?
    var primaryKey: [String] = []
    var ifNotExists = false
}

private struct StoredColumn {
    let name: String
    let type: String
    let isOptional: Bool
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

private func storedColumns(in structDecl: StructDeclSyntax) throws -> [StoredColumn] {
    var columns: [StoredColumn] = []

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
            columns.append(
                StoredColumn(
                    name: identifier.identifier.text,
                    type: typeName,
                    isOptional: isOptional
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
