//
//  SQLRenderer.swift
//  SQL
//
//  Created by Biao Luo on 19/04/2026.
//

import Foundation

/// Renders queries and statements as SQLite SQL. Values are written into the SQL as literals.
public struct SQLRenderer {
  public init() {}

  public func render(_ statement: DDLStatement) -> String {
    switch statement {
    case .createTable(let schema):
      return renderCreateTable(schema)
    case .dropTable(let name, let ifExists):
      return renderDropTable(name: name, ifExists: ifExists)
    case .createIndex(let definition):
      return renderCreateIndex(definition)
    case .dropIndex(let name, let ifExists):
      return renderDropIndex(name: name, ifExists: ifExists)
    case .alterTable(let statement):
      return render(statement)
    }
  }

  public func render(_ statement: AlterTableStatement) -> String {
    switch statement.operation {
    case .renameTable(let newName):
      return
        "ALTER TABLE \(renderIdentifier(statement.tableName)) RENAME TO \(renderIdentifier(newName))"
    case .renameColumn(let oldName, let newName):
      return
        "ALTER TABLE \(renderIdentifier(statement.tableName)) RENAME COLUMN \(renderIdentifier(oldName)) TO \(renderIdentifier(newName))"
    case .addColumn(let column):
      precondition(!column.isUnique, "SQLite cannot add a UNIQUE column: '\(column.name)'")
      precondition(
        column.isNullable || column.defaultSQLValue != nil,
        "SQLite cannot add a NOT NULL column without a default: '\(column.name)'"
      )
      return
        "ALTER TABLE \(renderIdentifier(statement.tableName)) ADD COLUMN \(renderColumnDefinition(column))"
    }
  }

  public func render(_ statement: DMLStatement) -> String {
    switch statement.kind {
    case .insert(let insertStatement):
      return render(insertStatement)
    case .insertDefaultValues(let insertStatement):
      return render(insertStatement)
    case .update(let updateStatement):
      return render(updateStatement)
    case .delete(let deleteStatement):
      return render(deleteStatement)
    }
  }

  public func renderCreateTable(_ schema: TableSchema) -> String {
    precondition(!schema.columns.isEmpty, "CREATE TABLE requires at least one column")
    for name in schema.primaryKey {
      guard let column = schema.columns.first(where: { $0.name == name }) else {
        preconditionFailure(
          "PRIMARY KEY column '\(name)' is not a column of table '\(schema.name)'")
      }
      // SQLite lets NULL into most primary keys, so an optional key column is a mistake.
      precondition(!column.isNullable, "PRIMARY KEY column '\(name)' cannot be optional")
    }

    let ifNotExists = schema.ifNotExists ? " IF NOT EXISTS" : ""

    let columnDefinitions = schema.columns.map(renderColumnDefinition).joined(separator: ", ")

    var parts: [String] = [columnDefinitions]
    if !schema.primaryKey.isEmpty {
      let pkColumns = schema.primaryKey.map(renderIdentifier).joined(separator: ", ")
      parts.append("PRIMARY KEY (\(pkColumns))")
    }

    let body = parts.joined(separator: ", ")
    return "CREATE TABLE\(ifNotExists) \(renderIdentifier(schema.name)) (\(body))"
  }

  public func renderDropTable(name: String, ifExists: Bool = false) -> String {
    let ifExistsToken = ifExists ? " IF EXISTS" : ""
    return "DROP TABLE\(ifExistsToken) \(renderIdentifier(name))"
  }

  public func renderCreateIndex(_ definition: IndexDefinition) -> String {
    precondition(!definition.columns.isEmpty, "CREATE INDEX requires at least one column")

    let unique = definition.isUnique ? "UNIQUE " : ""
    let ifNotExists = definition.ifNotExists ? " IF NOT EXISTS" : ""
    let columns = definition.columns.map(renderIdentifier).joined(separator: ", ")

    return
      "CREATE \(unique)INDEX\(ifNotExists) \(renderIdentifier(definition.name)) ON \(renderIdentifier(definition.tableName)) (\(columns))"
  }

  public func renderDropIndex(name: String, ifExists: Bool = false) -> String {
    let ifExistsToken = ifExists ? " IF EXISTS" : ""
    return "DROP INDEX\(ifExistsToken) \(renderIdentifier(name))"
  }

  public func render<Table>(_ statement: InsertStatement<Table>) -> String {
    let base = "\(statement.mode.sqlPrefix) INTO \(renderIdentifier(statement.table.name))"
    precondition(!statement.columns.isEmpty, "INSERT requires at least one column")
    precondition(!statement.rows.isEmpty, "INSERT requires at least one row")
    for row in statement.rows {
      precondition(
        row.count == statement.columns.count,
        "INSERT row has \(row.count) values for \(statement.columns.count) columns"
      )
    }

    let columns = statement.columns.map(renderIdentifier).joined(separator: ", ")
    let rows = statement.rows.map { row in
      "(" + row.map(renderLiteral).joined(separator: ", ") + ")"
    }.joined(separator: ", ")

    let conflictClause = statement.upsertClause.map(renderUpsertClause) ?? ""
    return "\(base) (\(columns)) VALUES \(rows)\(conflictClause)"
  }

  public func render(_ statement: InsertDefaultValuesStatement) -> String {
    "\(statement.mode.sqlPrefix) INTO \(renderIdentifier(statement.table.name)) DEFAULT VALUES"
  }

  public func render(_ statement: UpdateStatement) -> String {
    precondition(!statement.assignments.isEmpty, "UPDATE requires at least one assignment")

    let assignments = statement.assignments.map { assignment in
      "\(renderIdentifier(assignment.column)) = \(render(assignment.value))"
    }.joined(separator: ", ")

    var sql =
      "\(statement.mode.sqlPrefix) \(renderIdentifier(statement.table.name)) SET \(assignments)"

    if let whereClause = statement.whereClause {
      sql += " WHERE \(render(whereClause))"
    }

    return sql
  }

  public func render(_ statement: DeleteStatement) -> String {
    var sql = "DELETE FROM \(renderIdentifier(statement.table.name))"

    if let whereClause = statement.whereClause {
      sql += " WHERE \(render(whereClause))"
    }

    return sql
  }

  public func render(_ query: Query) -> String {
    let columns =
      query.selectedItems.isEmpty
      ? "*"
      : query.selectedItems.map(render).joined(separator: ", ")

    var sql = "SELECT \(columns) FROM \(renderTableSource(query.from))"

    for join in query.joins {
      sql += " \(join.kind.sqlToken) \(renderTableSource(join.source)) ON \(render(join.on))"
    }

    if let whereClause = query.whereClause {
      sql += " WHERE \(render(whereClause))"
    }

    return sql
  }

  public func render(_ selectable: some Selectable) -> String {
    render(selectable.node)
  }

  func render(_ expression: Expression) -> String {
    switch expression {
    case .column(let name):
      return renderIdentifier(name)
    case .qualifiedColumn(let reference):
      return renderColumnReference(reference)
    case .excludedColumn(let reference):
      return "excluded.\(renderIdentifier(reference.name))"
    case .literal(let value):
      return renderLiteral(value)
    case .functionCall(let call):
      return renderFunctionCall(call)
    case .comparison(let op, let lhs, let rhs):
      return "(\(render(lhs)) \(op.sqlToken) \(render(rhs)))"
    case .patternMatch(let op, let lhs, let rhs):
      return "(\(render(lhs)) \(op.sqlToken) \(render(rhs)))"
    case .membership(let op, let lhs, let values):
      let renderedValues = values.map(render).joined(separator: ", ")
      return "(\(render(lhs)) \(op.sqlTokens) (\(renderedValues)))"
    case .between(let expression, let lower, let upper, let negated):
      let token = negated ? "NOT BETWEEN" : "BETWEEN"
      return "(\(render(expression)) \(token) \(render(lower)) AND \(render(upper)))"
    case .isNull(let expression):
      return "(\(render(expression)) IS NULL)"
    case .isNotNull(let expression):
      return "(\(render(expression)) IS NOT NULL)"
    case .not(let expression):
      return "(NOT \(render(expression)))"
    case .and(let lhs, let rhs):
      return "(\(render(lhs)) AND \(render(rhs)))"
    case .or(let lhs, let rhs):
      return "(\(render(lhs)) OR \(render(rhs)))"
    }
  }

  private func renderIdentifier(_ identifier: String) -> String {
    let escaped = identifier.replacingOccurrences(of: "\"", with: "\"\"")
    return "\"\(escaped)\""
  }

  private func renderTableSource(_ source: TableSource) -> String {
    let tableName = renderIdentifier(source.schema.name)
    guard let alias = source.alias else {
      return tableName
    }

    return "\(tableName) AS \(renderIdentifier(alias))"
  }

  private func renderColumnReference(_ reference: ColumnReference) -> String {
    if let table = reference.table {
      return "\(renderIdentifier(table)).\(renderIdentifier(reference.name))"
    }

    return renderIdentifier(reference.name)
  }

  private func renderFunctionCall(_ call: SQLFunctionCall) -> String {
    let renderedArguments = call.arguments.map(renderFunctionArgument).joined(separator: ", ")
    return "\(call.name.sqlName)(\(renderedArguments))"
  }

  private func renderFunctionArgument(_ argument: SQLFunctionArgument) -> String {
    switch argument {
    case .expression(let expression):
      return render(expression)
    case .star:
      return "*"
    }
  }

  private func renderUpsertClause(_ clause: UpsertClause) -> String {
    let conflictTarget =
      clause.conflictColumns.map { columns in
        "(\(columns.map(renderIdentifier).joined(separator: ", ")))"
      } ?? ""

    switch clause.action {
    case .doNothing:
      return " ON CONFLICT\(conflictTarget.isEmpty ? "" : " \(conflictTarget)") DO NOTHING"
    case .update(let assignments):
      precondition(!assignments.isEmpty, "ON CONFLICT DO UPDATE requires at least one assignment")
      let renderedAssignments = assignments.map { assignment in
        "\(renderIdentifier(assignment.column)) = \(render(assignment.value))"
      }.joined(separator: ", ")
      return
        " ON CONFLICT\(conflictTarget.isEmpty ? "" : " \(conflictTarget)") DO UPDATE SET \(renderedAssignments)"
    }
  }

  private func renderColumnDefinition(_ column: any ColumnRepresentable) -> String {
    var parts: [String] = [renderIdentifier(column.name), column.sqlType.sqliteTypeName]

    if !column.isNullable {
      parts.append("NOT NULL")
    }

    if column.isUnique {
      parts.append("UNIQUE")
    }

    if let defaultValue = column.defaultSQLValue {
      parts.append("DEFAULT \(renderLiteral(defaultValue))")
    }

    return parts.joined(separator: " ")
  }

  private func renderLiteral(_ literal: SQLValue) -> String {
    switch literal {
    case .integer(let value):
      return String(value)
    case .double(let value):
      // SQLite has no literal for infinity, but reads a number too large for a double as one. It
      // stores NaN as NULL, which would lose the value without an error.
      precondition(!value.isNaN, "SQLite can't store NaN: it would become NULL")
      if value.isInfinite {
        return value < 0 ? "-9e999" : "9e999"
      }
      return String(value)
    case .text(let value):
      return "'\(value.replacingOccurrences(of: "'", with: "''"))'"
    case .boolean(let value):
      return value ? "TRUE" : "FALSE"
    case .timestamp(let value):
      let formatter = ISO8601DateFormatter()
      formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
      return "'\(formatter.string(from: value))'"
    case .blob(let value):
      let hex = value.map { String(format: "%02X", $0) }.joined()
      return "X'\(hex)'"
    case .null:
      return "NULL"
    }
  }
}
