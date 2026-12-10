//
//  SchemaMacro.swift
//  SQL
//
//  Created by Biao Luo on 23/04/2026.
//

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
      throw macroError("@Schema can only be attached to a struct", at: Syntax(node))
    }

    // The SQLTable conformance is an extension at file scope, which can't see a private type
    // nested in another one.
    let isPrivate = structDecl.modifiers.contains { $0.name.tokenKind == .keyword(.private) }
    if isPrivate && !context.lexicalContext.isEmpty {
      throw macroError(
        "@Schema can't be used on a private struct nested in another type: make it fileprivate",
        at: Syntax(node)
      )
    }

    let options = try parseOptions(from: node)
    let tableName = options.name ?? structDecl.name.text.lowercased()
    let accessPrefix = accessModifierPrefix(from: structDecl.modifiers)
    let columns = try storedColumns(in: structDecl)

    guard !columns.isEmpty else {
      throw macroError(
        "@Schema requires at least one property annotated with @Column",
        at: Syntax(node)
      )
    }

    let primaryKeyColumns = try resolvePrimaryKey(options: options, columns: columns, node: node)

    let columnMembers = columns.map { column -> DeclSyntax in
      let defaultSuffix = column.defaultExpression.map { ".default(\($0))" } ?? ""
      let uniqueSuffix = column.isUnique ? ".unique()" : ""
      // The column's type carries its nullability, so every optional spelling becomes `T?`.
      let columnType = column.isOptional ? "\(column.type)?" : column.type
      return DeclSyntax(
        stringLiteral:
          "\(accessPrefix)static let \(column.propertyName) = Column<\(columnType)>(name: \(swiftStringLiteral(column.columnName)), table: \(swiftStringLiteral(tableName)))\(uniqueSuffix)\(defaultSuffix)"
      )
    }

    let schemaColumns = columns.map(\.propertyName).joined(separator: ", ")
    let primaryKey = primaryKeyColumns.map(swiftStringLiteral).joined(separator: ", ")

    let schemaMember = DeclSyntax(
      stringLiteral:
        "\(accessPrefix)static let schema = TableSchema(name: \(swiftStringLiteral(tableName)), columns: [\(schemaColumns)], primaryKey: [\(primaryKey)], ifNotExists: \(options.ifNotExists ? "true" : "false"))"
    )

    let aliasedColumns = columns.map { column -> String in
      let columnType = column.isOptional ? "\(column.type)?" : column.type
      return """
            \(accessPrefix)var \(column.propertyName): Column<\(columnType)> {
                Column<\(columnType)>(name: \(swiftStringLiteral(column.columnName)), table: sqlAlias)
            }
        """
    }.joined(separator: "\n")

    // The struct's own name, so `Table` refers to it from inside the nested `Aliased`.
    let aliasedMember = DeclSyntax(
      stringLiteral: """
        \(accessPrefix)struct Aliased: SQLTableAlias {
            \(accessPrefix)typealias Table = \(structDecl.name.text)
            \(accessPrefix)let sqlAlias: String
        \(aliasedColumns)
        }
        """
    )

    let asMember = DeclSyntax(
      stringLiteral:
        "\(accessPrefix)static func `as`(_ alias: String) -> Aliased { Aliased(sqlAlias: alias) }"
    )

    return columnMembers + [schemaMember, aliasedMember, asMember]
  }

  public static func expansion(
    of node: AttributeSyntax,
    providingMembersOf declaration: some DeclGroupSyntax,
    conformingTo protocols: [TypeSyntax],
    in context: some MacroExpansionContext
  ) throws -> [DeclSyntax] {
    try expansion(of: node, providingMembersOf: declaration, in: context)
  }

  private static func resolvePrimaryKey(
    options: SchemaOptions,
    columns: [StoredColumn],
    node: AttributeSyntax
  ) throws -> [String] {
    guard !options.primaryKey.isEmpty else {
      return columns.filter(\.isPrimaryKey).map(\.columnName)
    }

    if let column = columns.first(where: \.isPrimaryKey) {
      throw macroError(
        "use either @Schema(primaryKey:) or @Column(.primaryKey), not both",
        at: column.sourceNode
      )
    }

    var seen = Set<String>()
    for name in options.primaryKey {
      guard let column = columns.first(where: { $0.columnName == name }) else {
        let known = columns.map(\.columnName).joined(separator: ", ")
        throw macroError(
          "primaryKey '\(name)' is not a column of this schema (columns: \(known))",
          at: Syntax(node)
        )
      }

      guard seen.insert(name).inserted else {
        throw macroError("primaryKey lists '\(name)' more than once", at: Syntax(node))
      }

      if column.isOptional {
        throw macroError(
          "primaryKey column '\(name)' cannot be optional: use a non-optional type such as '\(column.type)'",
          at: column.sourceNode
        )
      }
    }

    return options.primaryKey
  }
}

/// Adds the `SQLTable` conformance. The member expansion reports invalid input, so this adds
/// nothing then: a conformance without the generated `schema` would only add a second error.
extension SchemaMacro: ExtensionMacro {
  public static func expansion(
    of node: AttributeSyntax,
    attachedTo declaration: some DeclGroupSyntax,
    providingExtensionsOf type: some TypeSyntaxProtocol,
    conformingTo protocols: [TypeSyntax],
    in context: some MacroExpansionContext
  ) throws -> [ExtensionDeclSyntax] {
    guard !protocols.isEmpty,
      (try? expansion(of: node, providingMembersOf: declaration, in: context)) != nil
    else {
      return []
    }

    let conformances = protocols.map(\.trimmedDescription).joined(separator: ", ")
    return [try ExtensionDeclSyntax("extension \(type.trimmed): \(raw: conformances) {}")]
  }
}
