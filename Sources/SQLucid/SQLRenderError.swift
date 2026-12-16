//
//  SQLRenderError.swift
//  SQLucid
//

/// Why `SQLRenderer` couldn't render a statement. Each of these can depend on values only known
/// when the app runs, such as optionals that skip every line of a block, so `render` throws them
/// instead of stopping the app.
public enum SQLRenderError: Error, Equatable, Sendable, CustomStringConvertible {
  /// Every line of a block was skipped by `if`, `if let` or `switch`. `clause` names the block,
  /// such as `INSERT row 2`, `UPDATE` or `ON CONFLICT DO UPDATE`.
  case noColumnSet(clause: String)
  /// A multi-row insert was given an empty sequence.
  case noRows
  /// A row of a multi-row insert set other columns than the first row did.
  case rowsSetDifferentColumns(row: Int, columns: [String], firstRow: [String])
  /// A block set the same column twice, such as through an `if` after an unconditional line.
  case columnSetTwice(clause: String, column: String)
  /// A value read a column of a table or alias that the statement can't see, such as
  /// `.name(Post.title)` in an update of `users`. `reference` is the column, such as `posts.title`.
  case readsAnotherTable(clause: String, table: String, column: String, reference: String)
  /// A `Double` value was NaN, which SQLite would store as `NULL`.
  case notANumber
  /// `/` or `%` divided by a value of 0, such as `old.score / parts` when `parts` is 0. SQLite would
  /// return `NULL`. A column that is 0 can't be seen here, so dividing by one is optional instead.
  case divisionByZero
  /// A `LIMIT` or its offset was negative, such as from a page number that started at 0. SQLite
  /// would read a negative limit as no limit, and a negative offset as 0. `clause` is `LIMIT` or
  /// `OFFSET`.
  case negativeRowCount(clause: String, count: Int)
  /// `ADD COLUMN` named a `UNIQUE` column, which SQLite can't add to an existing table.
  case uniqueColumnAdded(column: String)
  /// `ADD COLUMN` named an `AUTOINCREMENT` column, a primary key, which SQLite can't add to an
  /// existing table.
  case autoIncrementColumnAdded(column: String)
  /// `ADD COLUMN` named a foreign key with a default. With foreign keys on, SQLite can't add one to
  /// a table that has rows. Make the column optional, with no default.
  case foreignKeyWithDefaultAdded(column: String)
  /// The statement needs more `?` placeholders than `SQLRenderer.maximumParameterCount`, such as
  /// a multi-row insert of thousands of rows. Insert the rows in smaller batches.
  case tooManyParameters(count: Int, limit: Int)

  public var description: String {
    switch self {
    case .noColumnSet(let clause) where clause.hasPrefix("INSERT"):
      "\(clause) sets no column: every line of its block was skipped. Use insertDefaultValues() to insert a row of defaults"
    case .noColumnSet(let clause):
      "\(clause) sets no column: every line of its block was skipped"
    case .noRows:
      "INSERT needs at least one row: the sequence is empty"
    case .rowsSetDifferentColumns(let row, let columns, let firstRow):
      "INSERT row \(row) sets \(columns), but row 1 sets \(firstRow): every row must set the same columns"
    case .columnSetTwice(let clause, let column):
      "\(clause) sets '\(column)' more than once"
    case .readsAnotherTable(let clause, let table, let column, let reference):
      "\(clause) on '\(table)' sets '\(column)' from '\(reference)', a column of another table or alias"
    case .notANumber:
      "SQLite can't store NaN: it would become NULL"
    case .divisionByZero:
      "The divisor of / or % is 0: SQLite would return NULL"
    case .negativeRowCount(let clause, let count):
      "\(clause) can't be negative: \(count)"
    case .uniqueColumnAdded(let column):
      "SQLite cannot add a UNIQUE column: '\(column)'"
    case .autoIncrementColumnAdded(let column):
      "SQLite cannot add a PRIMARY KEY column: '\(column)'"
    case .foreignKeyWithDefaultAdded(let column):
      "SQLite cannot add a foreign key column with a default: '\(column)'. Make it optional, with no default"
    case .tooManyParameters(let count, let limit):
      "The statement binds \(count) values, more than the limit of \(limit): split it into smaller statements"
    }
  }
}

/// Throws on lines that depend on values: none set, or a column set twice, and on a value that
/// reads a column of another table or alias, which SQLite rejects when it runs the statement.
/// Table names compare case-insensitively, as in SQLite.
func validate(_ assignments: [ColumnAssignment], of table: TableSchema, in clause: String) throws {
  guard !assignments.isEmpty else { throw SQLRenderError.noColumnSet(clause: clause) }
  var seen: Set<String> = []
  for assignment in assignments {
    guard seen.insert(assignment.column).inserted else {
      throw SQLRenderError.columnSetTwice(clause: clause, column: assignment.column)
    }
    try assignment.value.forEachNode { node in
      guard case .qualifiedColumn(let reference) = node,
        let other = reference.table, other.lowercased() != table.name.lowercased()
      else { return }
      throw SQLRenderError.readsAnotherTable(
        clause: clause, table: table.name, column: assignment.column,
        reference: "\(other).\(reference.name)")
    }
  }
}

extension SQLValue {
  var isZero: Bool {
    switch self {
    case .integer(let value): value == 0
    case .double(let value): value == 0
    default: false
    }
  }
}

extension Expression {
  /// Calls `visit` on this node and on each node below it.
  func forEachNode(_ visit: (Expression) throws -> Void) rethrows {
    try visit(self)
    switch self {
    case .column, .qualifiedColumn, .excludedColumn, .literal:
      return
    case .functionCall(let call):
      for case .expression(let argument) in call.arguments {
        try argument.forEachNode(visit)
      }
    case .arithmetic(_, let lhs, let rhs), .comparison(_, let lhs, let rhs),
      .patternMatch(_, let lhs, let rhs),
      .and(let lhs, let rhs), .or(let lhs, let rhs):
      try lhs.forEachNode(visit)
      try rhs.forEachNode(visit)
    case .membership(_, let lhs, let values):
      try lhs.forEachNode(visit)
      for value in values { try value.forEachNode(visit) }
    case .between(let operand, let lower, let upper, _):
      try operand.forEachNode(visit)
      try lower.forEachNode(visit)
      try upper.forEachNode(visit)
    case .isNull(let operand), .isNotNull(let operand), .not(let operand),
      .castToReal(let operand):
      try operand.forEachNode(visit)
    }
  }
}
