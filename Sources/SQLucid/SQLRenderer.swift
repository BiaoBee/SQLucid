//
//  SQLRenderer.swift
//  SQLucid
//
//  Created by Biao Luo on 19/04/2026.
//

import Foundation

/// Renders queries and statements as SQLite SQL.
///
/// `render` returns a write or query as an `SQLStatement`: SQL with a `?` for each value, and the
/// values to bind. `renderInline` returns the same SQL with the values written in as literals,
/// for logs and tests. DDL takes no placeholders in SQLite, so its methods return the SQL as a
/// `String` with literals.
///
/// Rendering throws `SQLRenderError` on mistakes that can depend on values, such as a block whose
/// lines were all skipped, and stops the app on statements only the internal API can build.
public struct SQLRenderer: Sendable {
  /// The most `?` placeholders `render` writes in one statement before it throws
  /// `SQLRenderError.tooManyParameters`. SQLite's default limit is 32,766.
  public let maximumParameterCount: Int

  public init(maximumParameterCount: Int = 32_766) {
    precondition(maximumParameterCount > 0, "maximumParameterCount must be positive")
    self.maximumParameterCount = maximumParameterCount
  }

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
      guard !column.isAutoIncrement else {
        throw SQLRenderError.autoIncrementColumnAdded(column: column.name)
      }
      guard column.foreignKey == nil || (column.defaultSQLValue ?? .null) == .null else {
        throw SQLRenderError.foreignKeyWithDefaultAdded(column: column.name)
      }
      precondition(
        column.isNullable || column.defaultSQLValue != nil,
        "SQLite cannot add a NOT NULL column without a default: '\(column.name)'"
      )
      let definition = try renderColumnDefinition(column)
      return "ALTER TABLE \(renderIdentifier(statement.tableName)) ADD COLUMN \(definition)"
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

    // SQLite takes AUTOINCREMENT only on the column itself, together with its PRIMARY KEY.
    let autoIncrement = schema.columns.first(where: \.isAutoIncrement)
    if let autoIncrement {
      precondition(
        schema.primaryKey == [autoIncrement.name],
        "AUTOINCREMENT column '\(autoIncrement.name)' must be the only PRIMARY KEY column of table '\(schema.name)'"
      )
    }

    let ifNotExists = schema.ifNotExists ? " IF NOT EXISTS" : ""

    let columnDefinitions = try schema.columns.map(renderColumnDefinition).joined(separator: ", ")

    var parts: [String] = [columnDefinitions]
    if !schema.primaryKey.isEmpty && autoIncrement == nil {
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

  // MARK: Writes and queries

  /// Throws `SQLRenderError` as `render(_:)` of the statement inside does.
  public func render(_ statement: DMLStatement) throws -> SQLStatement {
    try parameterized { try sql(for: statement, $0) }
  }

  /// Throws `SQLRenderError` as `render(_:)` of the statement inside does.
  public func renderInline(_ statement: DMLStatement) throws -> String {
    try inline { try sql(for: statement, $0) }
  }

  /// Throws `SQLRenderError` when a row sets no column, when rows set different columns, when
  /// the sequence of a multi-row insert was empty, when a block sets a column twice, on NaN, on a
  /// `Date` outside years 1 to 9999, and when the rows need more placeholders than
  /// `maximumParameterCount`.
  public func render<Table>(_ statement: InsertStatement<Table>) throws -> SQLStatement {
    try parameterized { try sql(for: statement, $0) }
  }

  /// Throws `SQLRenderError` as `render(_:)` does, apart from the placeholder limit.
  public func renderInline<Table>(_ statement: InsertStatement<Table>) throws -> String {
    try inline { try sql(for: statement, $0) }
  }

  public func render(_ statement: InsertDefaultValuesStatement) -> SQLStatement {
    SQLStatement(sql: sql(for: statement))
  }

  public func renderInline(_ statement: InsertDefaultValuesStatement) -> String {
    sql(for: statement)
  }

  /// Throws `SQLRenderError` when the block sets no column or a column twice, when a value reads
  /// another table or alias, on NaN, on a `Date` outside years 1 to 9999, on division by a value
  /// of 0, and when it needs more placeholders than `maximumParameterCount`.
  public func render(_ statement: UpdateStatement) throws -> SQLStatement {
    try parameterized { try sql(for: statement, $0) }
  }

  /// Throws `SQLRenderError` as `render(_:)` does, apart from the placeholder limit.
  public func renderInline(_ statement: UpdateStatement) throws -> String {
    try inline { try sql(for: statement, $0) }
  }

  /// Throws `SQLRenderError` on NaN, on a `Date` outside years 1 to 9999, on division by a value
  /// of 0, and when the condition needs more placeholders than `maximumParameterCount`.
  public func render(_ statement: DeleteStatement) throws -> SQLStatement {
    try parameterized { try sql(for: statement, $0) }
  }

  public func renderInline(_ statement: DeleteStatement) throws -> String {
    try inline { try sql(for: statement, $0) }
  }

  /// Throws `SQLRenderError` on NaN, on a `Date` outside years 1 to 9999, on division by a value
  /// of 0, on a negative `LIMIT` or offset, and when the query needs more placeholders than
  /// `maximumParameterCount`.
  public func render(_ query: Query) throws -> SQLStatement {
    try parameterized { try sql(for: query, $0) }
  }

  /// Throws `SQLRenderError` as `render(_:)` does, apart from the placeholder limit.
  public func renderInline(_ query: Query) throws -> String {
    try inline { try sql(for: query, $0) }
  }

  /// Renders an expression on its own, such as a condition to put in SQL of your own.
  public func render(_ selectable: some Selectable) throws -> SQLStatement {
    try parameterized { try sql(for: selectable.node, $0) }
  }

  public func renderInline(_ selectable: some Selectable) throws -> String {
    try inline { try sql(for: selectable.node, $0) }
  }

  func renderInline(_ expression: Expression) throws -> String {
    try inline { try sql(for: expression, $0) }
  }

  // MARK: Rendering in one pass

  /// Where values go as rendering writes the SQL left to right: into the SQL as literals, or out
  /// as arguments, in the order of their placeholders.
  private final class Values {
    let isInline: Bool
    var arguments: [SQLStatement.Argument] = []

    init(isInline: Bool) {
      self.isInline = isInline
    }
  }

  private func parameterized(_ build: (Values) throws -> String) throws -> SQLStatement {
    let values = Values(isInline: false)
    let sql = try build(values)
    guard values.arguments.count <= maximumParameterCount else {
      throw SQLRenderError.tooManyParameters(
        count: values.arguments.count, limit: maximumParameterCount)
    }
    return SQLStatement(sql: sql, arguments: values.arguments)
  }

  private func inline(_ build: (Values) throws -> String) throws -> String {
    try build(Values(isInline: true))
  }

  private func sql(for value: SQLValue, _ values: Values) throws -> String {
    if values.isInline {
      return try renderLiteral(value)
    }
    try values.arguments.append(SQLStatement.Argument(value))
    return "?"
  }

  private func sql(for statement: DMLStatement, _ values: Values) throws -> String {
    switch statement.kind {
    case .insert(let insertStatement):
      return try sql(for: insertStatement, values)
    case .insertDefaultValues(let insertStatement):
      return sql(for: insertStatement)
    case .update(let updateStatement):
      return try sql(for: updateStatement, values)
    case .delete(let deleteStatement):
      return try sql(for: deleteStatement, values)
    }
  }

  private func sql<Table>(for statement: InsertStatement<Table>, _ values: Values) throws -> String
  {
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
      let rendered = try columns.map { try sql(for: byColumn[$0]!, values) }
      rows.append("(" + rendered.joined(separator: ", ") + ")")
    }

    let renderedColumns = columns.map(renderIdentifier).joined(separator: ", ")
    let conflictClause =
      try statement.upsertClause.map { try sql(for: $0, of: statement.table, values) } ?? ""
    return "\(base) (\(renderedColumns)) VALUES \(rows.joined(separator: ", "))\(conflictClause)"
  }

  private func sql(for statement: InsertDefaultValuesStatement) -> String {
    "\(statement.mode.sqlPrefix) INTO \(renderIdentifier(statement.table.name)) DEFAULT VALUES"
  }

  private func sql(for statement: UpdateStatement, _ values: Values) throws -> String {
    try validate(statement.assignments, of: statement.table, in: "UPDATE")

    let table = renderIdentifier(statement.table.name)
    let assignments = try sql(for: statement.assignments, values)
    let condition = try sql("WHERE", statement.whereClause, values)
    return "\(statement.mode.sqlPrefix) \(table) SET \(assignments)\(condition)"
  }

  private func sql(for statement: DeleteStatement, _ values: Values) throws -> String {
    let condition = try sql("WHERE", statement.whereClause, values)
    return "DELETE FROM \(renderIdentifier(statement.table.name))\(condition)"
  }

  // Each clause is appended in SQL order, so the arguments stay in placeholder order. A new
  // clause goes in its place in this sequence.
  private func sql(for query: Query, _ values: Values) throws -> String {
    let columns =
      query.selectedItems.isEmpty
      ? "*"
      : try query.selectedItems.map { try self.sql(for: $0, values) }.joined(separator: ", ")

    let select = query.isDistinct ? "SELECT DISTINCT" : "SELECT"
    var sql = "\(select) \(columns) FROM \(renderTableSource(query.from))"

    for join in query.joins {
      let source = renderTableSource(join.source)
      sql += try " \(join.kind.sqlToken) \(source) ON \(self.sql(for: join.on, values))"
    }

    sql += try self.sql("WHERE", query.whereClause, values)
    if !query.groupings.isEmpty {
      let groupings = try query.groupings.map { try self.sql(for: $0, values) }
      sql += " GROUP BY \(groupings.joined(separator: ", "))"
    }
    sql += try self.sql("HAVING", query.havingClause, values)
    sql += try self.sql(orderBy: query.orderings, values)
    sql += try self.sql(limit: query.limit, values)

    return sql
  }

  /// The keyword, ` WHERE` or ` HAVING`, and its condition, or nothing when there is none.
  private func sql(_ keyword: String, _ condition: Expression?, _ values: Values) throws -> String {
    guard let condition else { return "" }
    return try " \(keyword) \(sql(for: condition, values))"
  }

  /// ` ORDER BY` and the orderings, or nothing when there are none.
  private func sql(orderBy orderings: [SQLOrdering], _ values: Values) throws -> String {
    guard !orderings.isEmpty else { return "" }
    let terms = try orderings.map { ordering in
      try "\(sql(for: ordering.node, values)) \(ordering.direction.sqlToken)"
    }
    return " ORDER BY \(terms.joined(separator: ", "))"
  }

  /// ` LIMIT` and any `OFFSET`, or nothing when there is no limit. SQLite reads a negative limit as
  /// no limit and a negative offset as 0, so both throw instead.
  private func sql(limit: LimitClause?, _ values: Values) throws -> String {
    guard let limit else { return "" }
    guard limit.count >= 0 else {
      throw SQLRenderError.negativeRowCount(clause: "LIMIT", count: limit.count)
    }
    let count = try sql(for: .integer(Int64(limit.count)), values)
    guard let offset = limit.offset else { return " LIMIT \(count)" }
    guard offset >= 0 else {
      throw SQLRenderError.negativeRowCount(clause: "OFFSET", count: offset)
    }
    return try " LIMIT \(count) OFFSET \(sql(for: .integer(Int64(offset)), values))"
  }

  /// The `column = value` list of `SET` or `DO UPDATE SET`.
  private func sql(for assignments: [ColumnAssignment], _ values: Values) throws -> String {
    try assignments.map { assignment in
      try "\(renderIdentifier(assignment.column)) = \(sql(for: assignment.value, values))"
    }.joined(separator: ", ")
  }

  /// A piece of an expression's SQL still to write.
  private enum Piece {
    case text(String)
    case node(Expression)
    case value(SQLValue)
  }

  /// Writes the pieces left to right with a stack of its own. The recursion this replaces used
  /// several kilobytes a level in debug builds, and overflowed a secondary thread at about 100.
  private func sql(for expression: Expression, _ values: Values) throws -> String {
    var pending = [Piece.node(expression)]
    var result = ""
    while let piece = pending.popLast() {
      switch piece {
      case .text(let text):
        result += text
      case .value(let value):
        result += try sql(for: value, values)
      case .node(let node):
        pending.append(contentsOf: try pieces(of: node).reversed())
      }
    }
    return result
  }

  private func pieces(of expression: Expression) throws -> [Piece] {
    func binary(_ lhs: Expression, _ token: String, _ rhs: Expression) -> [Piece] {
      [.text("("), .node(lhs), .text(" \(token) "), .node(rhs), .text(")")]
    }
    func list(_ items: [Piece]) -> [Piece] {
      Array(items.map { [$0] }.joined(separator: [.text(", ")]))
    }

    switch expression.kind {
    case .column(let name):
      return [.text(renderIdentifier(name))]
    case .qualifiedColumn(let reference):
      return [.text(renderColumnReference(reference))]
    case .excludedColumn(let reference):
      return [.text("excluded.\(renderIdentifier(reference.name))")]
    case .literal(let value):
      return [.value(value)]
    case .functionCall(let call):
      let arguments = call.arguments.map { argument -> Piece in
        switch argument {
        case .expression(let expression): .node(expression)
        case .star: .text("*")
        }
      }
      return [.text("\(call.name.sqlName)(")] + list(arguments) + [.text(")")]
    case .arithmetic(let op, let lhs, let rhs):
      if op == .divide || op == .remainder, case .literal(let divisor) = rhs.kind, divisor.isZero {
        throw SQLRenderError.divisionByZero
      }
      return binary(lhs, op.rawValue, rhs)
    case .castToReal(let operand):
      return [.text("CAST("), .node(operand), .text(" AS REAL)")]
    case .comparison(let op, let lhs, let rhs):
      return binary(lhs, op.sqlToken, rhs)
    case .patternMatch(let op, let lhs, let rhs):
      return binary(lhs, op.sqlToken, rhs)
    case .membership(let op, let lhs, let items):
      return [.text("("), .node(lhs), .text(" \(op.sqlTokens) (")] + list(items.map(Piece.node))
        + [.text("))")]
    case .between(let operand, let lower, let upper, let negated):
      let token = negated ? "NOT BETWEEN" : "BETWEEN"
      return [
        .text("("), .node(operand), .text(" \(token) "), .node(lower), .text(" AND "),
        .node(upper), .text(")"),
      ]
    case .isNull(let operand):
      return [.text("("), .node(operand), .text(" IS NULL)")]
    case .isNotNull(let operand):
      return [.text("("), .node(operand), .text(" IS NOT NULL)")]
    case .not(let operand):
      return [.text("(NOT "), .node(operand), .text(")")]
    case .logical(let op, let lhs, let rhs):
      return binary(lhs, op.rawValue, rhs)
    case .tooDeep:
      throw SQLRenderError.tooDeeplyNested(limit: Expression.depthLimit)
    }
  }

  private func sql(for clause: UpsertClause, of table: TableSchema, _ values: Values) throws
    -> String
  {
    let conflictTarget =
      clause.conflictColumns.map { columns in
        " (\(columns.map(renderIdentifier).joined(separator: ", ")))"
      } ?? ""

    switch clause.action {
    case .doNothing:
      return " ON CONFLICT\(conflictTarget) DO NOTHING"
    case .update(let assignments):
      try validate(assignments, of: table, in: "ON CONFLICT DO UPDATE")
      let renderedAssignments = try sql(for: assignments, values)
      return " ON CONFLICT\(conflictTarget) DO UPDATE SET \(renderedAssignments)"
    }
  }

  // MARK: Pieces

  // Escaping here and in `renderLiteral` needs `.literal`. Without it, matching is by `Character`,
  // and a quote followed by a combining mark is one `Character`, so it would end the quotes.
  private func renderIdentifier(_ identifier: String) -> String {
    // SQLite reads SQL as a C string, up to the first NUL. Names come from code, not values, so a
    // NUL is a mistake in it: `@Schema` reports one in the names it is given.
    precondition(
      !identifier.unicodeScalars.contains("\0"),
      "a name can't contain NUL, since SQLite would read the SQL only up to it: \(identifier.debugDescription)"
    )
    let escaped = identifier.replacingOccurrences(of: "\"", with: "\"\"", options: .literal)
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

  private func renderColumnDefinition(_ column: any ColumnRepresentable) throws -> String {
    var parts: [String] = [renderIdentifier(column.name), column.sqlType.sqliteTypeName]

    if !column.isNullable {
      parts.append("NOT NULL")
    }

    if column.isAutoIncrement {
      parts.append("PRIMARY KEY AUTOINCREMENT")
    }

    if column.isUnique {
      parts.append("UNIQUE")
    }

    if let defaultValue = column.defaultSQLValue {
      try parts.append("DEFAULT \(renderLiteral(defaultValue))")
    }

    if let foreignKey = column.foreignKey {
      parts.append(renderForeignKey(foreignKey, of: column))
    }

    return parts.joined(separator: " ")
  }

  private func renderForeignKey(_ foreignKey: ForeignKey, of column: any ColumnRepresentable)
    -> String
  {
    let actions = [("ON DELETE", foreignKey.onDelete), ("ON UPDATE", foreignKey.onUpdate)]
    let target = foreignKey.target()
    guard let table = target.table else {
      preconditionFailure(
        "'\(column.name)' references '\(target.name)', a column without a table: give it a table:")
    }
    var sql = "REFERENCES \(renderIdentifier(table)) (\(renderIdentifier(target.name)))"
    for case (let event, let action?) in actions {
      // The macro reports these two at compile time, so only a hand-written schema gets here.
      precondition(
        action != .setNull || column.isNullable,
        "\(event) SET NULL needs an optional column: '\(column.name)'")
      precondition(
        action != .setDefault || column.isNullable || column.defaultSQLValue != nil,
        "\(event) SET DEFAULT needs a default or an optional column: '\(column.name)'")
      sql += " \(event) \(action.sqlToken)"
    }
    return sql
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
      // SQLite would read the SQL only up to a NUL, so text with one is written as its UTF-8 bytes.
      if value.unicodeScalars.contains("\0") {
        let hex = value.utf8.map { String(format: "%02X", $0) }.joined()
        return "(CAST(X'\(hex)' AS TEXT))"
      }
      return "'\(value.replacingOccurrences(of: "'", with: "''", options: .literal))'"
    case .boolean(let value):
      return value ? "TRUE" : "FALSE"
    case .timestamp(let value):
      return try "'\(timestampText(value))'"
    case .blob(let value):
      let hex = value.map { String(format: "%02X", $0) }.joined()
      return "X'\(hex)'"
    case .null:
      return "NULL"
    }
  }
}

extension String {
  /// Whether SQLite reads the two as one name. It folds only ASCII letters, so `t` and `T` are one
  /// name, and `é` and `É` are two.
  func isSameSQLName(as other: String) -> Bool {
    func folded(_ name: String) -> [Unicode.Scalar] {
      name.unicodeScalars.map { scalar in
        ("A"..."Z").contains(scalar) ? Unicode.Scalar(scalar.value + 32)! : scalar
      }
    }
    return folded(self) == folded(other)
  }
}
