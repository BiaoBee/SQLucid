//
//  SQLRenderer.swift
//  SQL
//
//  Created by Biao Luo on 19/04/2026.
//

import Foundation

/// Renders queries and statements as SQLite SQL. Values are written into the SQL as literals.
/// Rendering throws `SQLRenderError` on mistakes that can depend on values, such as a block whose
/// lines were all skipped, and stops the app on statements only the internal API can build.
public struct SQLRenderer {
  public init() {}

  public func render(_ statement: DDLStatement) throws -> String {
    switch statement {
    case .createTable(let schema):
      return try renderCreateTable(schema)
    case .dropTable(let name, let ifExists):
      return renderDropTable(name: name, ifExists: ifExists)
    case .createIndex(let definition):
      return renderCreateIndex(definition)
    case .dropIndex(let name, let ifExists):
      return renderDropIndex(name: name, ifExists: ifExists)
    case .alterTable(let statement):
      return try render(statement)
    }
  }

  public func render(_ statement: AlterTableStatement) throws -> String {
    switch statement.operation {
    case .renameTable(let newName):
      return
        "ALTER TABLE \(renderIdentifier(statement.tableName)) RENAME TO \(renderIdentifier(newName))"
    case .renameColumn(let oldName, let newName):
      return
        "ALTER TABLE \(renderIdentifier(statement.tableName)) RENAME COLUMN \(renderIdentifier(oldName)) TO \(renderIdentifier(newName))"
    case .addColumn(let column):
      guard !column.isUnique else { throw SQLRenderError.uniqueColumnAdded(column: column.name) }
      precondition(
        column.isNullable || column.defaultSQLValue != nil,
        "SQLite cannot add a NOT NULL column without a default: '\(column.name)'"
      )
      let definition = try renderColumnDefinition(column)
      return "ALTER TABLE \(renderIdentifier(statement.tableName)) ADD COLUMN \(definition)"
    }
  }

  public func render(_ statement: DMLStatement) throws -> String {
    switch statement.kind {
    case .insert(let insertStatement):
      return try render(insertStatement)
    case .insertDefaultValues(let insertStatement):
      return render(insertStatement)
    case .update(let updateStatement):
      return try render(updateStatement)
    case .delete(let deleteStatement):
      return try render(deleteStatement)
    }
  }

  public func renderCreateTable(_ schema: TableSchema) throws -> String {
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

    let columnDefinitions = try schema.columns.map(renderColumnDefinition).joined(separator: ", ")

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

  /// Throws `SQLRenderError` when a row sets no column, when rows set different columns, when
  /// the sequence of a multi-row insert was empty, when a block sets a column twice, and on NaN.
  public func render<Table>(_ statement: InsertStatement<Table>) throws -> String {
    let base = "\(statement.mode.sqlPrefix) INTO \(renderIdentifier(statement.table.name))"
    guard let first = statement.rows.first else { throw SQLRenderError.noRows }

    let columns = first.map(\.column)
    var rows: [String] = []
    for (index, row) in statement.rows.enumerated() {
      // A row that sets nothing is numbered even alone, as `insertDefaultValues()` is the fix.
      let numbered = row.isEmpty || statement.rows.count > 1
      try validate(row, of: statement.table, in: numbered ? "INSERT row \(index + 1)" : "INSERT")
      let byColumn = Dictionary(uniqueKeysWithValues: row.map { ($0.column, $0.value) })
      guard Set(byColumn.keys) == Set(columns) else {
        throw SQLRenderError.rowsSetDifferentColumns(
          row: index + 1, columns: row.map(\.column), firstRow: columns)
      }
      let values = try columns.map { try render(byColumn[$0]!) }
      rows.append("(" + values.joined(separator: ", ") + ")")
    }

    let renderedColumns = columns.map(renderIdentifier).joined(separator: ", ")
    let conflictClause =
      try statement.upsertClause.map { try renderUpsertClause($0, of: statement.table) } ?? ""
    return "\(base) (\(renderedColumns)) VALUES \(rows.joined(separator: ", "))\(conflictClause)"
  }

  public func render(_ statement: InsertDefaultValuesStatement) -> String {
    "\(statement.mode.sqlPrefix) INTO \(renderIdentifier(statement.table.name)) DEFAULT VALUES"
  }

  /// Throws `SQLRenderError` when the block sets no column or a column twice, when a value reads
  /// another table or alias, and on NaN.
  public func render(_ statement: UpdateStatement) throws -> String {
    try validate(statement.assignments, of: statement.table, in: "UPDATE")

    let assignments = try statement.assignments.map { assignment in
      try "\(renderIdentifier(assignment.column)) = \(render(assignment.value))"
    }.joined(separator: ", ")

    var sql =
      "\(statement.mode.sqlPrefix) \(renderIdentifier(statement.table.name)) SET \(assignments)"

    if let whereClause = statement.whereClause {
      sql += try " WHERE \(render(whereClause))"
    }

    return sql
  }

  public func render(_ statement: DeleteStatement) throws -> String {
    var sql = "DELETE FROM \(renderIdentifier(statement.table.name))"

    if let whereClause = statement.whereClause {
      sql += try " WHERE \(render(whereClause))"
    }

    return sql
  }

  public func render(_ query: Query) throws -> String {
    let columns =
      try query.selectedItems.isEmpty
      ? "*"
      : query.selectedItems.map(render).joined(separator: ", ")

    var sql = "SELECT \(columns) FROM \(renderTableSource(query.from))"

    for join in query.joins {
      sql += try " \(join.kind.sqlToken) \(renderTableSource(join.source)) ON \(render(join.on))"
    }

    if let whereClause = query.whereClause {
      sql += try " WHERE \(render(whereClause))"
    }

    return sql
  }

  public func render(_ selectable: some Selectable) throws -> String {
    try render(selectable.node)
  }

  func render(_ expression: Expression) throws -> String {
    switch expression {
    case .column(let name):
      return renderIdentifier(name)
    case .qualifiedColumn(let reference):
      return renderColumnReference(reference)
    case .excludedColumn(let reference):
      return "excluded.\(renderIdentifier(reference.name))"
    case .literal(let value):
      return try renderLiteral(value)
    case .functionCall(let call):
      return try renderFunctionCall(call)
    case .comparison(let op, let lhs, let rhs):
      return try "(\(render(lhs)) \(op.sqlToken) \(render(rhs)))"
    case .patternMatch(let op, let lhs, let rhs):
      return try "(\(render(lhs)) \(op.sqlToken) \(render(rhs)))"
    case .membership(let op, let lhs, let values):
      let renderedValues = try values.map(render).joined(separator: ", ")
      return try "(\(render(lhs)) \(op.sqlTokens) (\(renderedValues)))"
    case .between(let expression, let lower, let upper, let negated):
      let token = negated ? "NOT BETWEEN" : "BETWEEN"
      return try "(\(render(expression)) \(token) \(render(lower)) AND \(render(upper)))"
    case .isNull(let expression):
      return try "(\(render(expression)) IS NULL)"
    case .isNotNull(let expression):
      return try "(\(render(expression)) IS NOT NULL)"
    case .not(let expression):
      return try "(NOT \(render(expression)))"
    case .and(let lhs, let rhs):
      return try "(\(render(lhs)) AND \(render(rhs)))"
    case .or(let lhs, let rhs):
      return try "(\(render(lhs)) OR \(render(rhs)))"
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

  private func renderFunctionCall(_ call: SQLFunctionCall) throws -> String {
    let renderedArguments = try call.arguments.map(renderFunctionArgument).joined(separator: ", ")
    return "\(call.name.sqlName)(\(renderedArguments))"
  }

  private func renderFunctionArgument(_ argument: SQLFunctionArgument) throws -> String {
    switch argument {
    case .expression(let expression):
      return try render(expression)
    case .star:
      return "*"
    }
  }

  private func renderUpsertClause(_ clause: UpsertClause, of table: TableSchema) throws -> String {
    let conflictTarget =
      clause.conflictColumns.map { columns in
        "(\(columns.map(renderIdentifier).joined(separator: ", ")))"
      } ?? ""

    switch clause.action {
    case .doNothing:
      return " ON CONFLICT\(conflictTarget.isEmpty ? "" : " \(conflictTarget)") DO NOTHING"
    case .update(let assignments):
      try validate(assignments, of: table, in: "ON CONFLICT DO UPDATE")
      let renderedAssignments = try assignments.map { assignment in
        try "\(renderIdentifier(assignment.column)) = \(render(assignment.value))"
      }.joined(separator: ", ")
      return
        " ON CONFLICT\(conflictTarget.isEmpty ? "" : " \(conflictTarget)") DO UPDATE SET \(renderedAssignments)"
    }
  }

  private func renderColumnDefinition(_ column: any ColumnRepresentable) throws -> String {
    var parts: [String] = [renderIdentifier(column.name), column.sqlType.sqliteTypeName]

    if !column.isNullable {
      parts.append("NOT NULL")
    }

    if column.isUnique {
      parts.append("UNIQUE")
    }

    if let defaultValue = column.defaultSQLValue {
      try parts.append("DEFAULT \(renderLiteral(defaultValue))")
    }

    return parts.joined(separator: " ")
  }

  private func renderLiteral(_ literal: SQLValue) throws -> String {
    switch literal {
    case .integer(let value):
      return String(value)
    case .double(let value):
      // SQLite has no literal for infinity, but reads a number too large for a double as one. It
      // stores NaN as NULL, which would lose the value without an error.
      guard !value.isNaN else { throw SQLRenderError.notANumber }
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
