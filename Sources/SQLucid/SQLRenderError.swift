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
  /// A `Date` was NaN, infinite or outside years 1 to 9999, such as from milliseconds passed as
  /// seconds. Those years can't be written as text that sorts: a year before 1 loses its era, and
  /// 10000 sorts before 9999. `Date.distantPast` and `Date.distantFuture` are inside.
  case dateOutOfRange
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
  /// An expression nests more than `limit` levels, such as a sum built with `+` in a long loop.
  /// SQLite fails on those, and on iOS 17 and 18 at fewer. `&&` and `||` chains and the lines of a
  /// condition block don't count: they are paired up, so 10,000 of them nest 14 levels.
  case tooDeeplyNested(limit: Int)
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
    case .dateOutOfRange:
      "A Date must be in years 1 to 9999 to be stored as text that sorts: check that its interval is in seconds, not milliseconds"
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
    case .tooDeeplyNested(let limit):
      "An expression nests more than \(limit) levels, which is too deep for SQLite: split it up"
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
      guard case .qualifiedColumn(let reference) = node.kind,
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
  /// Calls `visit` on this node and then on each node below it, left to right. It keeps its own
  /// stack, since recursion overflows a secondary thread's within a few hundred levels.
  func forEachNode(_ visit: (Expression) throws -> Void) rethrows {
    var pending = [self]
    while let node = pending.popLast() {
      try visit(node)
      pending.append(contentsOf: node.kind.children.reversed())
    }
  }
}
