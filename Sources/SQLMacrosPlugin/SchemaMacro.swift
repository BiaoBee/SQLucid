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
      throw MacroExpansionErrorMessage("@Schema can only be attached to a struct")
    }

    let options = try parseOptions(from: node)
    let tableName = options.name ?? structDecl.name.text.lowercased()
    let accessPrefix = accessModifierPrefix(from: structDecl.modifiers)
    let columns = try storedColumns(in: structDecl, context: context)
    let primaryKeyColumns =
      options.primaryKey.isEmpty
      ? columns.filter(\.isPrimaryKey).map(\.columnName)
      : options.primaryKey

    let columnMembers = columns.map { column -> DeclSyntax in
      let columnType = column.isOptional ? column.wrappedType : column.type
      let defaultSuffix = column.defaultExpression.map { ".default(\($0))" } ?? ""
      let uniqueSuffix = column.isUnique ? ".unique()" : ""
      let nullableSuffix =
        column.isPrimaryKey
        ? ".notNull()"
        : (column.isNullable ? ".nullable()" : (column.isOptional ? "" : ".notNull()"))
      return DeclSyntax(
        stringLiteral:
          "\(accessPrefix)static let \(column.propertyName) = Column<\(columnType)>(name: \(swiftStringLiteral(column.columnName)))\(nullableSuffix)\(uniqueSuffix)\(defaultSuffix)"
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
}
