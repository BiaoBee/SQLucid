//
//  AttributeParsing.swift
//  SQL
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
  let structName = structDecl.name.text.replacingOccurrences(of: "`", with: "")
  var columns: [StoredColumn] = []
  var seenColumnNames = Set<String>()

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

      let columnName = attributeFlags.explicitName ?? unescapedName
      if !seenColumnNames.insert(columnName).inserted {
        throw macroError("duplicate column name '\(columnName)'", at: sourceNode)
      }

      columns.append(
        StoredColumn(
          propertyName: propertyName,
          columnName: columnName,
          type: typeName,
          isOptional: isOptional,
          isUnique: attributeFlags.isUnique,
          isPrimaryKey: attributeFlags.isPrimaryKey,
          // A nil default is the same as having no default: the column is NULL when omitted.
          defaultExpression: attributeFlags.defaultExpression == "nil"
            ? nil : attributeFlags.defaultExpression,
          sourceNode: sourceNode
        )
      )
    }
  }

  return columns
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
        flags.explicitName = name
      case "default":
        flags.defaultExpression = argument.expression.trimmedDescription
      case nil:
        try applyColumnFlag(argument.expression, to: &flags)
      default:
        continue
      }
    }
  }

  return flags
}

func applyColumnFlag(_ expression: ExprSyntax, to flags: inout AttributeFlags) throws {
  switch expression.as(MemberAccessExprSyntax.self)?.declName.baseName.text {
  case "primaryKey":
    flags.isPrimaryKey = true
  case "unique":
    flags.isUnique = true
  case "nullable":
    // `ColumnFlag.nullable` is unavailable, so the compiler already reports it with a message
    // saying what to write instead. Reporting it here too would show the error twice.
    break
  default:
    throw macroError(
      "@Column flags must be written directly: .primaryKey or .unique",
      at: Syntax(expression)
    )
  }
}
