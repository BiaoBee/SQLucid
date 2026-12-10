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
          "\(accessPrefix)static let \(column.propertyName) = Column<\(columnType)>(name: \(swiftStringLiteral(column.columnName)))\(uniqueSuffix)\(defaultSuffix)"
      )
    }

    let schemaColumns = columns.map(\.propertyName).joined(separator: ", ")
    let primaryKey = primaryKeyColumns.map(swiftStringLiteral).joined(separator: ", ")

    let schemaMember = DeclSyntax(
      stringLiteral:
        "\(accessPrefix)static let schema = TableSchema(name: \(swiftStringLiteral(tableName)), columns: [\(schemaColumns)], primaryKey: [\(primaryKey)], ifNotExists: \(options.ifNotExists ? "true" : "false"))"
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
