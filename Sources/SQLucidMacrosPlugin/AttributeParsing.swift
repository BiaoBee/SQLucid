//
//  AttributeParsing.swift
//  SQLucid
//
//  Created by Biao Luo on 23/04/2026.
//

import Foundation
import SwiftSyntax
import SwiftSyntaxMacros

func parseOptions(from node: AttributeSyntax) throws -> SchemaOptions {
  var options = SchemaOptions()

  guard let arguments = node.arguments?.as(LabeledExprListSyntax.self) else {
    return options
  }

  for argument in arguments {
    switch argument.label?.text {
    case "name":
      guard let value = stringLiteralValue(argument.expression) else {
        throw macroError("@Schema name must be a string literal", at: Syntax(argument.expression))
      }
      try checkNoNUL(value, at: Syntax(argument.expression))
      options.name = value
    case "primaryKey":
      guard let array = argument.expression.as(ArrayExprSyntax.self) else {
        throw macroError(
          "@Schema primaryKey must be an array literal",
          at: Syntax(argument.expression)
        )
      }

      options.primaryKey = try array.elements.map { element in
        guard let value = stringLiteralValue(element.expression) else {
          throw macroError(
            "@Schema primaryKey elements must be string literals",
            at: Syntax(element.expression)
          )
        }
        return value
      }
    case "ifNotExists":
      guard let value = boolLiteralValue(argument.expression) else {
        throw macroError(
          "@Schema ifNotExists must be a boolean literal",
          at: Syntax(argument.expression)
        )
      }
      options.ifNotExists = value
    default:
      continue
    }
  }

  return options
}

/// SQLite reads SQL as a C string, up to the first NUL, so a name can't contain one.
private func checkNoNUL(_ name: String, at node: Syntax) throws {
  if name.unicodeScalars.contains("\0") {
    throw macroError(
      "a name can't contain NUL, since SQLite would read the SQL only up to it", at: node)
  }
}

/// Names `@Schema` generates: `schema` and `as(_:)` on the struct, `sqlAlias` on `Aliased`,
/// `_assignments` and `_setting(_:)` on `Values`, and the nested types and type aliases
/// themselves. `Columns` has `_column`, but its column members are static, so a column can still
/// be named that.
let reservedPropertyNames: Set<String> = [
  "schema", "as", "sqlAlias", "_assignments", "_setting", "Values", "Aliased", "Columns",
  "InsertValues", "UpdateValues",
]

/// The nested types `@Schema` generates. Inside the struct, these names mean the generated types.
let generatedTypeNames = ["Values", "Aliased", "Columns", "InsertValues", "UpdateValues"]

/// Stops on a nested type that would clash with a generated one.
func checkNestedTypeNames(in structDecl: StructDeclSyntax) throws {
  for member in structDecl.memberBlock.members {
    if let name = nestedTypeName(member.decl),
      generatedTypeNames.contains(name.text.replacingOccurrences(of: "`", with: ""))
    {
      throw macroError(
        "@Schema generates a nested type named '\(name.text)': rename this one",
        at: Syntax(name)
      )
    }
  }
}

private func nestedTypeName(_ decl: DeclSyntax) -> TokenSyntax? {
  if let type = decl.as(StructDeclSyntax.self) { return type.name }
  if let type = decl.as(EnumDeclSyntax.self) { return type.name }
  if let type = decl.as(ClassDeclSyntax.self) { return type.name }
  if let type = decl.as(ActorDeclSyntax.self) { return type.name }
  if let type = decl.as(TypeAliasDeclSyntax.self) { return type.name }
  if let type = decl.as(ProtocolDeclSyntax.self) { return type.name }
  return nil
}

/// Whether a column's type names a generated type unqualified, such as `Values` or `[Values]`,
/// which inside the struct would mean the generated type rather than the user's.
func namesGeneratedType(_ type: TypeSyntax) -> String? {
  for token in type.tokens(viewMode: .sourceAccurate) {
    guard case .identifier(let text) = token.tokenKind, generatedTypeNames.contains(text) else {
      continue
    }
    if token.previousToken(viewMode: .sourceAccurate)?.tokenKind != .period {
      return text
    }
  }
  return nil
}

func storedColumns(in structDecl: StructDeclSyntax) throws -> [StoredColumn] {
  try checkNestedTypeNames(in: structDecl)
  if let attribute = columnInsideIfConfig(in: structDecl.memberBlock.members) {
    throw macroError(
      "@Column can't be inside #if, since @Schema can't tell which branch is compiled and would leave the column out of the table: move it out of the #if",
      at: Syntax(attribute)
    )
  }
  let structName = structDecl.name.text.replacingOccurrences(of: "`", with: "")
  var columns: [StoredColumn] = []
  // Each column name so far, by its SQLite-folded spelling.
  var seenColumnNames: [String: String] = [:]

  for member in structDecl.memberBlock.members {
    guard let variable = member.decl.as(VariableDeclSyntax.self) else {
      continue
    }

    let attributes = variable.attributes.compactMap { $0.as(AttributeSyntax.self) }
    let attributeFlags = try attributeFlags(from: attributes)

    // ColumnMacro reports @Column on a static, computed, or tuple property.
    guard attributeFlags.included, !variable.isStatic else {
      continue
    }

    let sourceNode = attributeFlags.sourceNode ?? Syntax(variable)

    for binding in variable.bindings {
      guard !binding.isComputed,
        let identifier = binding.pattern.as(IdentifierPatternSyntax.self)
      else {
        continue
      }

      // A backticked property such as `order` maps to the SQL column "order".
      let propertyName = identifier.identifier.text
      let unescapedName = propertyName.replacingOccurrences(of: "`", with: "")

      guard !reservedPropertyNames.contains(unescapedName) else {
        throw macroError(
          "a @Column property cannot be named '\(unescapedName)': @Schema generates a member with that name",
          at: sourceNode
        )
      }

      // `Values` refers to the column as `Struct.name`, which inside it would find the method.
      guard unescapedName != structName else {
        throw macroError(
          "a @Column property cannot have its struct's name, '\(structName)': rename one of them",
          at: sourceNode
        )
      }

      guard let typeAnnotation = binding.typeAnnotation else {
        throw macroError("@Column properties must declare a type", at: Syntax(binding))
      }

      if let generated = namesGeneratedType(typeAnnotation.type) {
        throw macroError(
          "inside a @Schema struct, '\(generated)' means the type @Schema generates: qualify this one with its module, such as 'MyModule.\(generated)', or rename it",
          at: Syntax(typeAnnotation.type)
        )
      }

      let (typeName, isOptional) = unwrappedType(from: typeAnnotation.type)
      try validateColumnType(typeName, at: Syntax(typeAnnotation.type))

      if attributeFlags.isPrimaryKey && isOptional {
        throw macroError(
          "a primary key cannot be optional: use a non-optional type such as '\(typeName)'",
          at: Syntax(typeAnnotation.type)
        )
      }

      if let defaultExpression = attributeFlags.defaultExpression {
        try validateDefaultExpression(
          defaultExpression,
          for: typeName,
          isOptional: isOptional,
          sourceNode: sourceNode
        )
      }

      let referencesCall = try referencesCall(
        for: attributeFlags, isOptional: isOptional, at: sourceNode)

      let columnName = attributeFlags.explicitName ?? unescapedName
      if let seen = seenColumnNames[sqliteFolded(columnName)] {
        throw macroError(
          seen == columnName
            ? "duplicate column name '\(columnName)'"
            : "column '\(columnName)' has the same name as '\(seen)', since SQLite ignores the case of names",
          at: sourceNode
        )
      }
      seenColumnNames[sqliteFolded(columnName)] = columnName

      columns.append(
        StoredColumn(
          propertyName: propertyName,
          columnName: columnName,
          type: typeName,
          isOptional: isOptional,
          isUnique: attributeFlags.isUnique,
          isPrimaryKey: attributeFlags.isPrimaryKey,
          isAutoIncrement: attributeFlags.isAutoIncrement,
          // A nil default is the same as having no default: the column is NULL when omitted.
          defaultExpression: attributeFlags.defaultExpression == "nil"
            ? nil : attributeFlags.defaultExpression,
          referencesCall: referencesCall,
          sourceNode: sourceNode
        )
      )
    }
  }

  return columns
}

/// The first `@Column` inside an `#if`, at any depth. The macro sees every branch and can't tell
/// which one is compiled, so it would leave such a column out of the table.
private func columnInsideIfConfig(in members: MemberBlockItemListSyntax) -> AttributeSyntax? {
  for member in members {
    guard let ifConfig = member.decl.as(IfConfigDeclSyntax.self) else {
      continue
    }
    for clause in ifConfig.clauses {
      guard case .decls(let decls) = clause.elements else {
        continue
      }
      for decl in decls {
        let column = decl.decl.as(VariableDeclSyntax.self)?.attributes.lazy
          .compactMap { $0.as(AttributeSyntax.self) }
          .first { $0.baseName == "Column" }
        if let column {
          return column
        }
      }
      if let column = columnInsideIfConfig(in: decls) {
        return column
      }
    }
  }
  return nil
}

/// The name as SQLite compares it: it folds only ASCII letters, so `id` and `ID` are one name, and
/// `é` and `É` are two.
func sqliteFolded(_ name: String) -> String {
  var scalars = String.UnicodeScalarView()
  for scalar in name.unicodeScalars {
    if ("A"..."Z").contains(scalar), let lower = Unicode.Scalar(scalar.value + 32) {
      scalars.append(lower)
    } else {
      scalars.append(scalar)
    }
  }
  return String(scalars)
}

func attributeFlags(from attributes: [AttributeSyntax]) throws -> AttributeFlags {
  var flags = AttributeFlags()

  for attribute in attributes where attribute.baseName == "Column" {
    flags.included = true
    flags.sourceNode = Syntax(attribute)

    guard let arguments = attribute.arguments?.as(LabeledExprListSyntax.self) else {
      continue
    }

    for argument in arguments {
      switch argument.label?.text {
      case "name":
        guard let name = stringLiteralValue(argument.expression) else {
          throw macroError(
            "@Column name must be a string literal",
            at: Syntax(argument.expression)
          )
        }
        try checkNoNUL(name, at: Syntax(argument.expression))
        flags.explicitName = name
      case "default":
        flags.defaultExpression = argument.expression.trimmedDescription
      case "references":
        guard let type = argument.expression.as(MemberAccessExprSyntax.self),
          type.declName.baseName.text == "self", let base = type.base
        else {
          throw macroError(
            "@Column references must name a table's type, such as User.self",
            at: Syntax(argument.expression)
          )
        }
        flags.foreignKey.table = base.trimmedDescription
      case "column":
        guard let name = stringLiteralValue(argument.expression), isPropertyName(name) else {
          throw macroError(
            "@Column column must be the name of a property of the referenced table, such as \"id\"",
            at: Syntax(argument.expression)
          )
        }
        flags.foreignKey.column = name
      case "onDelete":
        flags.foreignKey.onDelete = try foreignKeyAction(argument.expression, label: "onDelete")
      case "onUpdate":
        flags.foreignKey.onUpdate = try foreignKeyAction(argument.expression, label: "onUpdate")
      case nil:
        try applyColumnFlag(argument.expression, to: &flags)
      default:
        continue
      }
    }
  }

  return flags
}

private func isPropertyName(_ name: String) -> Bool {
  guard let first = name.first, first.isLetter || first == "_" else {
    return false
  }
  return name.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" }
}

private let foreignKeyActions: Set<String> = [
  "noAction", "restrict", "cascade", "setNull", "setDefault",
]

private func foreignKeyAction(_ expression: ExprSyntax, label: String) throws -> String {
  guard let action = expression.as(MemberAccessExprSyntax.self)?.declName.baseName.text,
    foreignKeyActions.contains(action)
  else {
    throw macroError(
      "@Column \(label) must be written directly, such as .cascade", at: Syntax(expression))
  }
  return action
}

/// The call that makes the column a foreign key, or nil when it isn't one. It names the referenced
/// column as code, `User.id`, so the compiler checks that it exists and has the same type.
private func referencesCall(
  for flags: AttributeFlags, isOptional: Bool, at node: Syntax
) throws -> String? {
  let options = flags.foreignKey
  guard let table = options.table else {
    if options.column != nil || options.onDelete != nil || options.onUpdate != nil {
      throw macroError("column:, onDelete: and onUpdate: need references:", at: node)
    }
    return nil
  }

  var arguments = ["\(table).\(options.column ?? "id")"]
  for (label, action) in [("onDelete", options.onDelete), ("onUpdate", options.onUpdate)] {
    guard let action else { continue }
    if action == "setNull" && !isOptional {
      throw macroError("\(label): .setNull needs an optional property", at: node)
    }
    if action == "setDefault" && !isOptional && flags.defaultExpression == nil {
      throw macroError(
        "\(label): .setDefault needs a default: or an optional property", at: node)
    }
    arguments.append("\(label): .\(action)")
  }
  return ".references(\(arguments.joined(separator: ", ")))"
}

func applyColumnFlag(_ expression: ExprSyntax, to flags: inout AttributeFlags) throws {
  switch expression.as(MemberAccessExprSyntax.self)?.declName.baseName.text {
  case "primaryKey":
    flags.isPrimaryKey = true
  case "unique":
    flags.isUnique = true
  case "autoIncrement":
    flags.isAutoIncrement = true
  case "nullable":
    // `ColumnFlag.nullable` is unavailable, so the compiler already reports it with a message
    // saying what to write instead. Reporting it here too would show the error twice.
    break
  default:
    throw macroError(
      "@Column flags must be written directly: .primaryKey, .unique or .autoIncrement",
      at: Syntax(expression)
    )
  }
}
