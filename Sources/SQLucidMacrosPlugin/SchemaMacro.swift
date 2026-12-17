//
//  SchemaMacro.swift
//  SQLucid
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
    // In a module with MainActor default isolation, the struct and every member without an
    // annotation would be on the main actor, so neither the conformances nor rendering off the
    // main actor would compile. The nested types' own members follow their type.
    let memberPrefix = "\(accessPrefix)nonisolated "
    let columns = try storedColumns(in: structDecl)

    guard !columns.isEmpty else {
      throw macroError(
        "@Schema requires at least one property annotated with @Column",
        at: Syntax(node)
      )
    }

    let primaryKeyColumns = try resolvePrimaryKey(options: options, columns: columns, node: node)

    if let column = columns.first(where: \.isAutoIncrement),
      primaryKeyColumns != [column.columnName]
    {
      throw macroError(
        ".autoIncrement needs the table's only primary key: @Column(.primaryKey, .autoIncrement)",
        at: column.sourceNode
      )
    }

    let columnMembers = columns.map { column -> DeclSyntax in
      let defaultSuffix = column.defaultExpression.map { ".default(\($0))" } ?? ""
      let referencesSuffix = column.referencesCall ?? ""
      let uniqueSuffix = column.isUnique ? ".unique()" : ""
      // The column's type carries its nullability, so every optional spelling becomes `T?`.
      let columnType = column.isOptional ? "\(column.type)?" : column.type
      let autoIncrementSuffix = column.isAutoIncrement ? ".autoIncrement()" : ""
      // The type is written out when a call after it depends on it, so that a mistake there is one
      // error and not one for each use of the column.
      let needsType = column.referencesCall != nil || column.isAutoIncrement
      let annotation = needsType ? ": Column<\(columnType)>" : ""
      return DeclSyntax(
        stringLiteral:
          "\(memberPrefix)static let \(column.propertyName)\(annotation) = Column<\(columnType)>(name: \(swiftStringLiteral(column.columnName)), table: \(swiftStringLiteral(tableName)))\(autoIncrementSuffix)\(uniqueSuffix)\(defaultSuffix)\(referencesSuffix)"
      )
    }

    let schemaColumns = columns.map(\.propertyName).joined(separator: ", ")
    let primaryKey = primaryKeyColumns.map(swiftStringLiteral).joined(separator: ", ")

    let schemaMember = DeclSyntax(
      stringLiteral:
        "\(memberPrefix)static let schema = TableSchema(name: \(swiftStringLiteral(tableName)), columns: [\(schemaColumns)], primaryKey: [\(primaryKey)], ifNotExists: \(options.ifNotExists ? "true" : "false"))"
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
        \(memberPrefix)struct Aliased: SQLTableAlias {
            \(accessPrefix)typealias Table = \(structDecl.name.text)
            \(accessPrefix)let sqlAlias: String
        \(aliasedColumns)
        }
        """
    )

    let asMember = DeclSyntax(
      stringLiteral:
        "\(memberPrefix)static func `as`(_ alias: String) -> Aliased { Aliased(sqlAlias: alias) }"
    )

    // One method per column, both static and instance, so a block's first line can start with a
    // dot, `.id(1)`, and each next line continues the chain: `.name("Ada")`. Each takes a value,
    // and under `SQLWrite.Update` also a column or expression of the column's type, and an
    // optional column also a non-optional column or expression. Under `SQLWrite.Insert`, a column
    // or expression finds an unavailable method that says an insert takes values. The operand is
    // `some SQLOperand<…>` rather than a named generic, which a user type of the same name would
    // shadow, and the mode is `_Mode` for the same reason.
    let typeName = structDecl.name.text
    let valuesMethods = columns.map { column -> String in
      let columnType = column.isOptional ? "\(column.type)?" : column.type
      let name = column.propertyName
      var operandTypes = [columnType]
      if column.isOptional {
        operandTypes.append(column.type)
      }
      let operandMethods = operandTypes.map { operandType in
        """
            \(accessPrefix)static func \(name)(_ value: some SQLOperand<\(operandType)>) -> Values where _Mode == SQLWrite.Update {
                Values().\(name)(value)
            }
            \(accessPrefix)func \(name)(_ value: some SQLOperand<\(operandType)>) -> Values where _Mode == SQLWrite.Update {
                _setting(\(typeName).\(name).set(value))
            }
        """
      }.joined(separator: "\n")
      let insertTakesValues = swiftStringLiteral(
        "an insert takes values, not columns or expressions: it has no row to read them from")
      // Without these, a wrong value on a block's first line reports that the instance method
      // can't be used on the type, which names neither the column nor its type.
      let unescapedName = name.replacingOccurrences(of: "`", with: "")
      let mismatch = swiftStringLiteral("'\(unescapedName)' is a column of type \(columnType)")
      return """
            @available(*, unavailable, message: \(mismatch))
            \(accessPrefix)static func \(name)<T>(_ value: T) -> Values {
                Values()
            }
            @available(*, unavailable, message: \(mismatch))
            \(accessPrefix)func \(name)<T>(_ value: T) -> Values {
                Values()
            }
            \(accessPrefix)static func \(name)(_ value: \(columnType)) -> Values {
                Values().\(name)(value)
            }
            \(accessPrefix)func \(name)(_ value: \(columnType)) -> Values {
                _setting(\(typeName).\(name).set(value))
            }
        \(operandMethods)
            @available(*, unavailable, message: \(insertTakesValues))
            \(accessPrefix)static func \(name)(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                Values()
            }
            @available(*, unavailable, message: \(insertTakesValues))
            \(accessPrefix)func \(name)(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                Values()
            }
        """
    }.joined(separator: "\n")

    let valuesMember = DeclSyntax(
      stringLiteral: """
        \(memberPrefix)struct Values<_Mode>: SQLColumnValues {
            \(accessPrefix)var _assignments: [ColumnAssignment] = []
            \(accessPrefix)init() {}
        \(valuesMethods)
        }
        """
    )

    // One static member per column, so a parameter of type `Columns` takes `.email`, and only
    // this table's columns. The initializer is private, so no other column can be wrapped.
    let columnsMembers = columns.map { column in
      "    \(accessPrefix)static var \(column.propertyName): Columns { Columns(\(typeName).\(column.propertyName)) }"
    }.joined(separator: "\n")

    let columnsMember = DeclSyntax(
      stringLiteral: """
        \(memberPrefix)struct Columns: SQLTableColumns {
            \(accessPrefix)let _column: any ColumnRepresentable
            private init(_ column: any ColumnRepresentable) {
                _column = column
            }
        \(columnsMembers)
        }
        """
    )

    let valuesAliases = [
      DeclSyntax(stringLiteral: "\(accessPrefix)typealias InsertValues = Values<SQLWrite.Insert>"),
      DeclSyntax(stringLiteral: "\(accessPrefix)typealias UpdateValues = Values<SQLWrite.Update>"),
    ]

    return columnMembers + [schemaMember, aliasedMember, asMember, valuesMember] + valuesAliases
      + [columnsMember]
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

/// Adds the `SQLTable` and `SQLWritableTable` conformances. Both are named, although the second
/// implies the first: from another file, the compiler doesn't see a conformance that a macro's
/// extension only implies, and `FROM(User.self)` fails to compile. The member expansion reports invalid input, so this adds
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
    // `nonisolated`, so the conformances aren't isolated to the main actor in a module with MainActor
    // default isolation.
    return [
      try ExtensionDeclSyntax("nonisolated extension \(type.trimmed): \(raw: conformances) {}")
    ]
  }
}
