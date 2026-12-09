//
//  AttributeParsing.swift
//  SQL
//
//  Created by Biao Luo on 23/04/2026.
//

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
      guard let value = boolLiteralValue(argument.expression) else {
        throw MacroExpansionErrorMessage("@Schema ifNotExists must be a boolean literal")
      }
      options.ifNotExists = value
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

func storedColumns(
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
          defaultExpression: attributeFlags.defaultExpression
        )
      )
    }
  }

  return columns
}

func attributeFlags(from attributes: [AttributeSyntax]) -> AttributeFlags {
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
    default:
      continue
    }
  }

  return flags
}

func applyColumnFlag(_ expression: ExprSyntax, to flags: inout AttributeFlags) {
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

func columnFlagName(from expression: ExprSyntax) -> String? {
  if let member = expression.as(MemberAccessExprSyntax.self) {
    return member.declName.baseName.text
  }

  if let decl = expression.as(DeclReferenceExprSyntax.self) {
    return decl.baseName.text
  }

  return nil
}
