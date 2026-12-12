//
//  DML.swift
//  SQL
//
//  Created by Biao Luo on 19/04/2026.
//

import Foundation

/// What an insert does when it conflicts with a constraint: fail, as `INSERT` does, replace the
/// existing row, or skip the new one. `onConflictDoNothing` and `onConflictUpdate` give more
/// control.
public enum InsertMode: Sendable, Equatable {
  case insert
  case orReplace
  case orIgnore

  var sqlPrefix: String {
    switch self {
    case .insert: "INSERT"
    case .orReplace: "INSERT OR REPLACE"
    case .orIgnore: "INSERT OR IGNORE"
    }
  }
}

/// What an update does when it conflicts with a constraint, as SQLite's `UPDATE OR …` forms.
public enum UpdateMode: Sendable, Equatable {
  case update
  case orReplace
  case orIgnore
  case orAbort
  case orFail
  case orRollback

  var sqlPrefix: String {
    switch self {
    case .update: "UPDATE"
    case .orReplace: "UPDATE OR REPLACE"
    case .orIgnore: "UPDATE OR IGNORE"
    case .orAbort: "UPDATE OR ABORT"
    case .orFail: "UPDATE OR FAIL"
    case .orRollback: "UPDATE OR ROLLBACK"
    }
  }
}

/// The `ON CONFLICT` clause of an insert, made by `onConflictDoNothing` or `onConflictUpdate`.
public struct UpsertClause: Sendable, Equatable {
  let conflictColumns: [String]?
  let action: UpsertAction
}

/// What an upsert does with the row that conflicts.
public enum UpsertAction: Sendable, Equatable {
  case doNothing
  case update(assignments: [ColumnAssignment])
}

/// An `INSERT`, made by `User.insert { … }`. `Table` is the `@Schema` type it inserts into, so
/// `onConflictUpdate` can take the same `.column(…)` lines.
public struct InsertStatement<Table>: Sendable {
  let table: TableSchema
  let columns: [String]
  let rows: [[SQLValue]]
  let mode: InsertMode
  let upsertClause: UpsertClause?

  /// Untyped: values aren't checked against their columns. Public code inserts through
  /// `User.insert { … }`, whose lines take each column's type.
  init(
    table: TableSchema,
    columns: [String],
    rows: [[SQLValue]],
    mode: InsertMode = .insert,
    upsertClause: UpsertClause? = nil
  ) {
    self.table = table
    self.columns = columns
    self.rows = rows
    self.mode = mode
    self.upsertClause = upsertClause
  }

  func with(_ upsertClause: UpsertClause) -> InsertStatement {
    InsertStatement(
      table: table, columns: columns, rows: rows, mode: mode, upsertClause: upsertClause)
  }

  /// The same statement, without its table type.
  var untyped: InsertStatement<Void> {
    InsertStatement<Void>(
      table: table, columns: columns, rows: rows, mode: mode, upsertClause: upsertClause)
  }

  /// On a conflict with any constraint, keeps the existing row.
  public func onConflictDoNothing() -> InsertStatement {
    with(UpsertClause(conflictColumns: nil, action: .doNothing))
  }

  func onConflictDoNothing(columns: [any ColumnRepresentable]) -> InsertStatement {
    with(UpsertClause(conflictColumns: conflictTarget(columns), action: .doNothing))
  }

  /// Stops on a target column of another table or alias. The typed methods take the table's own
  /// `Columns`, so only the untyped ones the tests use can reach this.
  private func conflictTarget(_ columns: [any ColumnRepresentable]) -> [String] {
    for column in columns {
      if let other = column.table {
        precondition(
          other.lowercased() == table.name.lowercased(),
          "ON CONFLICT on '\(table.name)' names '\(other).\(column.name)', a column of another table or alias"
        )
      }
    }
    return columns.map(\.name)
  }

  func onConflictUpdate(
    columns: [any ColumnRepresentable]?, assignments: [ColumnAssignment]
  ) -> InsertStatement {
    checkAssignments(assignments, of: table, in: "ON CONFLICT DO UPDATE", allowsExcluded: true)
    return with(
      UpsertClause(
        conflictColumns: columns.map(conflictTarget), action: .update(assignments: assignments)))
  }
}

// The two `onConflictUpdate(_:)` overloads differ only in their block's parameters, which picks
// one unambiguously.
// swift-format-ignore: AmbiguousTrailingClosureOverload
extension InsertStatement where Table: SQLWritableTable {
  /// On a conflict, keeps the existing row. `columns` is the conflict target, a primary key or
  /// unique columns of the table, each written with a leading dot: `columns: .id` or
  /// `columns: .email, .name`. It takes at least one column, and only columns of this table.
  public func onConflictDoNothing(columns first: Table.Columns, _ rest: Table.Columns...)
    -> InsertStatement
  {
    onConflictDoNothing(columns: ([first] + rest).map(\._column))
  }

  /// On a conflict with any constraint, updates the existing row, as the other
  /// `onConflictUpdate` methods do.
  public func onConflictUpdate(
    @ColumnValuesBuilder<Table.UpdateValues> _ content: () -> Table.UpdateValues
  ) -> InsertStatement {
    onConflictUpdate(columns: nil, assignments: content()._assignments)
  }

  /// On a conflict with any constraint, updates the existing row from `old` and `excluded`, as
  /// the other `onConflictUpdate` methods do.
  public func onConflictUpdate(
    @ColumnValuesBuilder<Table.UpdateValues> _ content: (
      SQLOldRow<Table>, SQLExcludedRow<Table>
    ) -> Table.UpdateValues
  ) -> InsertStatement {
    onConflictUpdate(
      columns: nil, assignments: content(SQLOldRow(), SQLExcludedRow())._assignments)
  }

  /// On a conflict, updates the existing row, setting a column on each line, as `update` does.
  /// `columns` is the conflict target, as in `onConflictDoNothing`. At least one line must remain
  /// after `if`, or building the statement stops. To read the row the insert tried to write, take
  /// `old` and `excluded`, as in the other form.
  public func onConflictUpdate(
    columns first: Table.Columns, _ rest: Table.Columns...,
    @ColumnValuesBuilder<Table.UpdateValues> set content: () -> Table.UpdateValues
  ) -> InsertStatement {
    onConflictUpdate(
      columns: ([first] + rest).map(\._column), assignments: content()._assignments)
  }

  /// On a conflict, updates the existing row from `old`, the row already in the table, and
  /// `excluded`, the row the insert tried to write:
  ///
  /// ```swift
  /// User.insert { … }.onConflictUpdate(columns: .id) { old, excluded in
  ///   .name(excluded.name)
  ///   .notes(old.notes.coalesce(with: excluded.notes))
  /// }
  /// ```
  ///
  /// Write `_` for the one a block doesn't use: `{ _, excluded in … }`.
  public func onConflictUpdate(
    columns first: Table.Columns, _ rest: Table.Columns...,
    @ColumnValuesBuilder<Table.UpdateValues> set content: (
      SQLOldRow<Table>, SQLExcludedRow<Table>
    ) -> Table.UpdateValues
  ) -> InsertStatement {
    onConflictUpdate(
      columns: ([first] + rest).map(\._column),
      assignments: content(SQLOldRow(), SQLExcludedRow())._assignments)
  }
}

/// `INSERT INTO … DEFAULT VALUES`, made by `User.insertDefaultValues()`. It has no `onConflict`
/// methods, since SQLite doesn't allow an upsert after `DEFAULT VALUES`.
public struct InsertDefaultValuesStatement: Sendable {
  let table: TableSchema
  let mode: InsertMode
}

/// A column and its new value, made by `set`. Each `.column(…)` line of an `insert`, `update` or
/// `onConflictUpdate` block makes one.
public struct ColumnAssignment: Sendable, Equatable {
  let column: String
  /// The table or alias of the column, if it has one, so a column of another table can be caught.
  let table: String?
  let value: Expression
}

/// Stops on assignments that are almost certainly mistakes. SQLite accepts a column set twice,
/// keeping one of its values, and a target column of another table or alias, which renders
/// unqualified and would set this table's column of the same name, if it had one. It rejects a
/// value that reads another table or alias, or `excluded` outside an upsert, but only when it runs
/// the statement. Table names compare case-insensitively, as in SQLite.
func checkAssignments(
  _ assignments: [ColumnAssignment], of table: TableSchema, in clause: String,
  allowsExcluded: Bool = false
) {
  precondition(
    !assignments.isEmpty, "\(clause) sets no column: every line of its block was skipped")
  var seen: Set<String> = []
  for assignment in assignments {
    if let other = assignment.table {
      precondition(
        other.lowercased() == table.name.lowercased(),
        "\(clause) on '\(table.name)' sets '\(other).\(assignment.column)', a column of another table or alias"
      )
    }
    precondition(
      seen.insert(assignment.column).inserted,
      "\(clause) sets '\(assignment.column)' more than once")
    checkValue(
      assignment.value, of: assignment.column, table: table, clause: clause,
      allowsExcluded: allowsExcluded)
  }
}

/// Stops on a value that reads a column the statement can't see.
private func checkValue(
  _ value: Expression, of column: String, table: TableSchema, clause: String,
  allowsExcluded: Bool
) {
  func check(_ node: Expression) {
    switch node {
    case .column, .literal:
      return
    case .qualifiedColumn(let reference):
      precondition(
        reference.table?.lowercased() ?? table.name.lowercased() == table.name.lowercased(),
        "\(clause) on '\(table.name)' sets '\(column)' from '\(reference.table ?? "").\(reference.name)', a column of another table or alias"
      )
    case .excludedColumn(let reference):
      precondition(
        allowsExcluded,
        "\(clause) sets '\(column)' from 'excluded.\(reference.name)': excluded is only readable in onConflictUpdate"
      )
      precondition(
        reference.table?.lowercased() ?? table.name.lowercased() == table.name.lowercased(),
        "\(clause) on '\(table.name)' sets '\(column)' from the excluded '\(reference.table ?? "").\(reference.name)': excluded is the row inserted into '\(table.name)'"
      )
    case .functionCall(let call):
      for case .expression(let argument) in call.arguments {
        check(argument)
      }
    case .comparison(_, let lhs, let rhs), .patternMatch(_, let lhs, let rhs),
      .and(let lhs, let rhs), .or(let lhs, let rhs):
      check(lhs)
      check(rhs)
    case .membership(_, let lhs, let values):
      check(lhs)
      values.forEach(check)
    case .between(let operand, let lower, let upper, _):
      check(operand)
      check(lower)
      check(upper)
    case .isNull(let operand), .isNotNull(let operand), .not(let operand):
      check(operand)
    }
  }

  check(value)
}

/// An `UPDATE`, made by `User.update { … }` or `User.update(where:) { … }`.
public struct UpdateStatement: Sendable {
  let table: TableSchema
  let assignments: [ColumnAssignment]
  let whereClause: Expression?
  let mode: UpdateMode

  init(
    table: TableSchema,
    assignments: [ColumnAssignment],
    whereClause: Expression? = nil,
    mode: UpdateMode = .update
  ) {
    self.table = table
    self.assignments = assignments
    self.whereClause = whereClause
    self.mode = mode
  }
}

/// A `DELETE`, made by `User.delete()` or `User.delete(where:)`.
public struct DeleteStatement: Sendable {
  let table: TableSchema
  let whereClause: Expression?

  init(table: TableSchema, whereClause: Expression? = nil) {
    self.table = table
    self.whereClause = whereClause
  }
}

/// A statement to render with `SQLRenderer.render(_:)`, such as `.insert(User.insert { … })`.
public struct DMLStatement: Sendable {
  enum Kind: Sendable {
    case insert(InsertStatement<Void>)
    case insertDefaultValues(InsertDefaultValuesStatement)
    case update(UpdateStatement)
    case delete(DeleteStatement)
  }

  let kind: Kind

  public static func insert<Table>(_ statement: InsertStatement<Table>) -> DMLStatement {
    DMLStatement(kind: .insert(statement.untyped))
  }

  public static func insert(_ statement: InsertDefaultValuesStatement) -> DMLStatement {
    DMLStatement(kind: .insertDefaultValues(statement))
  }

  public static func update(_ statement: UpdateStatement) -> DMLStatement {
    DMLStatement(kind: .update(statement))
  }

  public static func delete(_ statement: DeleteStatement) -> DMLStatement {
    DMLStatement(kind: .delete(statement))
  }
}

extension Column where T: SQLRepresentable {
  /// Sets the column to `value`. Only an optional column takes nil, which sets it to `NULL`, so
  /// `User.name.set(nil)` doesn't compile when `name` is a `Column<String>`. The `.name(…)` lines
  /// that `@Schema` generates are written with these.
  public func set(_ value: T) -> ColumnAssignment {
    ColumnAssignment(column: name, table: table, value: .literal(T.sqlValue(value)))
  }

  /// Sets the column from another column or an expression. Only `update` and `onConflictUpdate`
  /// can use these: an insert has no row to read them from.
  public func set<E: SQLOperand>(_ expression: E) -> ColumnAssignment where E.Value == T {
    ColumnAssignment(column: name, table: table, value: expression.node)
  }

  /// Sets an optional column from a non-optional column or expression.
  public func set<Wrapped, E: SQLOperand>(_ expression: E) -> ColumnAssignment
  where T == Wrapped?, E.Value == Wrapped {
    ColumnAssignment(column: name, table: table, value: expression.node)
  }

  /// The value an upsert tried to write to this column. Public code reads it through the
  /// `excluded` row of `onConflictUpdate`, which exists only there.
  var excluded: SQLExpression<T> {
    SQLExpression(.excludedColumn(ColumnReference(table: table, name: name)))
  }
}

// MARK: - Writing to a table

/// The `.column(…)` lines of an `insert`, `update` or `onConflictUpdate` block. `@Schema`
/// generates a conforming `Values<Mode>` type with one method per column, such as `.name("Ada")`,
/// so each line takes its column's type. Under `SQLWrite.Update`, a line also takes a column or
/// an expression. Its members start with `_`, since columns share the namespace.
public protocol SQLColumnValues: Sendable {
  init()
  var _assignments: [ColumnAssignment] { get set }
}

extension SQLColumnValues {
  /// Adds a line. The generated methods call this.
  public func _setting(_ assignment: ColumnAssignment) -> Self {
    var values = self
    values._assignments.append(assignment)
    return values
  }
}

/// A column of one table, written with a leading dot where the table's columns are expected:
/// `User.index(name: "users_email", columns: .email)` or `onConflictDoNothing(columns: .id)`.
/// `@Schema` generates a conforming `Columns` type with one static member per column, so a column
/// of another table doesn't compile there. Its member starts with `_`, since columns share the
/// namespace.
public protocol SQLTableColumns: Sendable {
  var _column: any ColumnRepresentable { get }
}

/// The row before an update, passed as `old` to `User.update(where:) { old in … }`. `old.name`
/// is the table's `name` column, so it renders as `User.name` does, and reads the value the row
/// had before the update.
@dynamicMemberLookup
public struct SQLOldRow<Table: SQLWritableTable> {
  /// The table under its own name, so its columns render as the table's.
  let row: Table.Aliased

  init() {
    row = Table.`as`(Table.schema.name)
  }

  public subscript<Value>(dynamicMember column: KeyPath<Table.Aliased, Column<Value>>)
    -> Column<Value>
  {
    row[keyPath: column]
  }

  /// Catches a name that isn't a column, such as `old.titel`, so the error is on that name.
  /// Without it, the update's block fails to type-check, and the compiler blames the number of
  /// its parameters.
  @available(*, unavailable, message: "not a column of this table")
  public subscript(dynamicMember name: String) -> Column<String> {
    fatalError()
  }
}

/// The row an upsert tried to insert, passed as `excluded` to
/// `onConflictUpdate { old, excluded in … }`. `excluded.name` renders as SQLite's
/// `excluded."name"`. It exists only inside that block, so it can't be read where there is no
/// excluded row, and has only the inserted table's columns.
@dynamicMemberLookup
public struct SQLExcludedRow<Table: SQLWritableTable> {
  let row: Table.Aliased

  init() {
    row = Table.`as`(Table.schema.name)
  }

  public subscript<Value>(dynamicMember column: KeyPath<Table.Aliased, Column<Value>>)
    -> SQLExpression<Value>
  {
    row[keyPath: column].excluded
  }

  /// Catches a name that isn't a column, such as `excluded.titel`, so the error is on that name.
  @available(*, unavailable, message: "not a column of this table")
  public subscript(dynamicMember name: String) -> SQLExpression<String> {
    fatalError()
  }
}

/// Marks what a block of `.column(…)` lines writes, as the generated `Values<Mode>` type's
/// parameter: `Values<SQLWrite.Insert>` takes only values, since an insert has no row to read a
/// column from, and `Values<SQLWrite.Update>` also takes columns and expressions.
public enum SQLWrite {
  public enum Insert {}
  public enum Update {}
}

/// A table that can be written with `.column(…)` lines, and whose columns can be named with a
/// leading dot, `.email`. `@Schema` adds this conformance.
public protocol SQLWritableTable: SQLTable {
  /// The lines of an `insert`, which take values only: `Values<SQLWrite.Insert>`.
  associatedtype InsertValues: SQLColumnValues
  /// The lines of an `update` or `onConflictUpdate`, which also take columns and expressions:
  /// `Values<SQLWrite.Update>`.
  associatedtype UpdateValues: SQLColumnValues
  associatedtype Columns: SQLTableColumns
  /// The table under an alias. Under the table's own name, it gives `old` in an update its
  /// columns.
  associatedtype Aliased: SQLTableAlias where Aliased.Table == Self

  static func `as`(_ alias: String) -> Aliased
}

extension SQLWritableTable {
  /// Inserts one row, setting a column on each line:
  ///
  /// ```swift
  /// User.insert {
  ///   .id(1)
  ///   .name("Ada")
  ///   if let email {
  ///     .email(email)
  ///   }
  /// }
  /// ```
  ///
  /// Columns left out get their default. At least one line must remain after `if`, or building
  /// the statement stops: `insertDefaultValues()` inserts a row of defaults.
  public static func insert(
    mode: InsertMode = .insert,
    @ColumnValuesBuilder<InsertValues> _ content: () -> InsertValues
  ) -> InsertStatement<Self> {
    schema.insertStatement(rows: [content()._assignments], mode: mode)
  }

  /// Inserts one row for each element, in one statement:
  ///
  /// ```swift
  /// User.insert(users) { user in
  ///   .id(user.id)
  ///   .name(user.name)
  /// }
  /// ```
  ///
  /// Every row must set the same columns, in any order, or building the statement stops. So
  /// must an empty sequence, which leaves nothing to insert.
  public static func insert<Row>(
    _ rows: some Sequence<Row>,
    mode: InsertMode = .insert,
    @ColumnValuesBuilder<InsertValues> _ content: (Row) -> InsertValues
  ) -> InsertStatement<Self> {
    schema.insertStatement(rows: rows.map { content($0)._assignments }, mode: mode)
  }

  /// Inserts a row of defaults: `INSERT INTO … DEFAULT VALUES`.
  public static func insertDefaultValues(mode: InsertMode = .insert)
    -> InsertDefaultValuesStatement
  {
    schema.insertDefaultValues(mode: mode)
  }

  /// Updates every row, setting a column on each line, as in `insert`. The condition on
  /// `update(where:)` is required, so a missing condition can't turn a targeted update into this
  /// one.
  public static func update(
    mode: UpdateMode = .update,
    @ColumnValuesBuilder<UpdateValues> _ content: () -> UpdateValues
  ) -> UpdateStatement {
    schema.update(assignments: content()._assignments, whereClause: nil, mode: mode)
  }

  /// Updates every row, building values from `old`, the row before the update, as
  /// `update(where:)` does.
  public static func update(
    mode: UpdateMode = .update,
    @ColumnValuesBuilder<UpdateValues> _ content: (SQLOldRow<Self>) -> UpdateValues
  ) -> UpdateStatement {
    schema.update(assignments: content(SQLOldRow())._assignments, whereClause: nil, mode: mode)
  }

  /// Updates the rows that match `condition`, setting a column on each line:
  ///
  /// ```swift
  /// User.update(where: User.id == 1) {
  ///   .name(User.name.upper())
  ///   if let email {
  ///     .email(email)
  ///   }
  /// }
  /// ```
  ///
  /// A value can be a column or an expression, read from the row being updated, and a column left
  /// out keeps its value. At least one line must remain after `if`, or building the statement
  /// stops.
  public static func update(
    where condition: some SQLOperand<Bool>,
    mode: UpdateMode = .update,
    @ColumnValuesBuilder<UpdateValues> _ content: () -> UpdateValues
  ) -> UpdateStatement {
    schema.update(assignments: content()._assignments, whereClause: condition.node, mode: mode)
  }

  /// Updates the rows that match `condition`, building values from `old`, the row before the
  /// update:
  ///
  /// ```swift
  /// User.update(where: User.id == 1) { old in
  ///   .name(old.name.upper())
  ///   .email(old.email.lower())
  /// }
  /// ```
  ///
  /// `old.name` renders as `User.name` does. Every line reads the old row, even after an earlier
  /// line sets the same column, so `.a(old.b)` and `.b(old.a)` swap two columns.
  public static func update(
    where condition: some SQLOperand<Bool>,
    mode: UpdateMode = .update,
    @ColumnValuesBuilder<UpdateValues> _ content: (SQLOldRow<Self>) -> UpdateValues
  ) -> UpdateStatement {
    schema.update(
      assignments: content(SQLOldRow())._assignments, whereClause: condition.node, mode: mode)
  }

  /// Deletes every row. The condition on `delete(where:)` is required, so a missing condition
  /// can't turn a targeted delete into this one.
  public static func delete() -> DeleteStatement {
    schema.delete()
  }

  public static func delete(where condition: some SQLOperand<Bool>) -> DeleteStatement {
    schema.delete(where: condition)
  }
}

/// Collects the `.column(…)` lines of an `insert`, `update` or `onConflictUpdate` block. Lines
/// that follow each other chain into one value, and the builder joins the values that `if`,
/// `if let` and `switch` separate. A column left out of an insert gets its default, and one left
/// out of an update keeps its value.
@resultBuilder
public enum ColumnValuesBuilder<Values: SQLColumnValues> {
  public static func buildExpression(_ values: Values) -> Values {
    values
  }

  @available(
    *, unavailable, message: "write the column with a leading dot, such as '.name(value)'"
  )
  public static func buildExpression(_ assignment: ColumnAssignment) -> Values {
    Values()
  }

  @available(*, unavailable, message: "each line sets a column, such as '.name(value)'")
  public static func buildExpression<Value>(_ value: some SQLOperand<Value>) -> Values {
    Values()
  }

  public static func buildPartialBlock(first: Values) -> Values {
    first
  }

  public static func buildPartialBlock(accumulated: Values, next: Values) -> Values {
    var values = accumulated
    values._assignments += next._assignments
    return values
  }

  public static func buildOptional(_ component: Values?) -> Values {
    component ?? Values()
  }

  public static func buildEither(first component: Values) -> Values {
    component
  }

  public static func buildEither(second component: Values) -> Values {
    component
  }

  public static func buildLimitedAvailability(_ component: Values) -> Values {
    component
  }

  @available(*, unavailable, message: "a column is set once: write each line on its own")
  public static func buildArray(_ components: [Values]) -> Values {
    Values()
  }

  @available(
    *, unavailable,
    message:
      "a block sets at least one column: to insert a row of only defaults, use insertDefaultValues()"
  )
  public static func buildBlock() -> Values {
    Values()
  }
}

// MARK: - Untyped statements

// Writes on a `TableSchema`, with `set` lines. The typed entry points above build on these, and
// the tests reach them through `@testable` to render statements on hand-written schemas.

extension TableSchema {
  func insert(mode: InsertMode = .insert, @AssignmentBuilder _ values: () -> [ColumnAssignment])
    -> InsertStatement<Void>
  {
    insertStatement(rows: [values()], mode: mode)
  }

  func insert<Row>(
    _ rows: some Sequence<Row>, mode: InsertMode = .insert,
    @AssignmentBuilder _ values: (Row) -> [ColumnAssignment]
  ) -> InsertStatement<Void> {
    insertStatement(rows: rows.map(values), mode: mode)
  }

  func insertStatement<Table>(rows: [[ColumnAssignment]], mode: InsertMode)
    -> InsertStatement<Table>
  {
    var columns: [String]?
    var rendered: [[SQLValue]] = []

    for (index, row) in rows.enumerated() {
      checkInsertRow(row, number: index + 1)
      guard let first = columns else {
        columns = row.map(\.column)
        rendered.append(row.map(\.literalValue))
        continue
      }

      let byColumn = Dictionary(uniqueKeysWithValues: row.map { ($0.column, $0.literalValue) })
      precondition(
        Set(byColumn.keys) == Set(first),
        "INSERT row \(index + 1) sets \(row.map(\.column)), but row 1 sets \(first): every row must set the same columns"
      )
      rendered.append(first.map { byColumn[$0]! })
    }

    guard let columns else {
      preconditionFailure("INSERT needs at least one row: the sequence is empty")
    }

    return InsertStatement(table: self, columns: columns, rows: rendered, mode: mode)
  }

  private func checkInsertRow(_ row: [ColumnAssignment], number: Int) {
    precondition(
      !row.isEmpty,
      "INSERT row \(number) sets no column: every line of its block was skipped. Use insertDefaultValues() to insert a row of defaults"
    )
    checkAssignments(row, of: self, in: "INSERT")
  }

  func insertDefaultValues(mode: InsertMode = .insert) -> InsertDefaultValuesStatement {
    InsertDefaultValuesStatement(table: self, mode: mode)
  }

  func update(mode: UpdateMode = .update, @AssignmentBuilder _ content: () -> [ColumnAssignment])
    -> UpdateStatement
  {
    update(assignments: content(), whereClause: nil, mode: mode)
  }

  func update(
    where condition: some SQLOperand<Bool>, mode: UpdateMode = .update,
    @AssignmentBuilder _ content: () -> [ColumnAssignment]
  ) -> UpdateStatement {
    update(assignments: content(), whereClause: condition.node, mode: mode)
  }

  func update(assignments: [ColumnAssignment], whereClause: Expression?, mode: UpdateMode)
    -> UpdateStatement
  {
    checkAssignments(assignments, of: self, in: "UPDATE")
    return UpdateStatement(
      table: self, assignments: assignments, whereClause: whereClause, mode: mode)
  }

  func delete() -> DeleteStatement {
    DeleteStatement(table: self, whereClause: nil)
  }

  func delete(where condition: some SQLOperand<Bool>) -> DeleteStatement {
    DeleteStatement(table: self, whereClause: condition.node)
  }
}

extension InsertStatement where Table == Void {
  func onConflictDoNothing(
    columns first: any ColumnRepresentable, _ rest: any ColumnRepresentable...
  ) -> InsertStatement {
    onConflictDoNothing(columns: [first] + rest)
  }

  func onConflictUpdate(@AssignmentBuilder _ content: () -> [ColumnAssignment])
    -> InsertStatement
  {
    onConflictUpdate(columns: nil, assignments: content())
  }

  func onConflictUpdate(
    columns first: any ColumnRepresentable, _ rest: any ColumnRepresentable...,
    @AssignmentBuilder set content: () -> [ColumnAssignment]
  ) -> InsertStatement {
    onConflictUpdate(columns: [first] + rest, assignments: content())
  }
}

extension ColumnAssignment {
  /// The value of an insert. Stops on a column or expression: `VALUES` has no row to read one
  /// from.
  fileprivate var literalValue: SQLValue {
    guard case .literal(let value) = value else {
      preconditionFailure(
        "INSERT sets '\(column)' from a column or expression: an insert takes values")
    }
    return value
  }
}

/// Collects the `set` lines of the untyped statements above, as `ColumnValuesBuilder` collects
/// `.column(…)` lines.
@resultBuilder
enum AssignmentBuilder {
  static func buildExpression(_ assignment: ColumnAssignment) -> [ColumnAssignment] {
    [assignment]
  }

  @available(*, unavailable, message: "each line sets a column: write 'column.set(value)'")
  static func buildExpression<Value>(_ value: some SQLOperand<Value>) -> [ColumnAssignment] {
    []
  }

  static func buildPartialBlock(first: [ColumnAssignment]) -> [ColumnAssignment] {
    first
  }

  static func buildPartialBlock(
    accumulated: [ColumnAssignment], next: [ColumnAssignment]
  ) -> [ColumnAssignment] {
    accumulated + next
  }

  static func buildOptional(_ component: [ColumnAssignment]?) -> [ColumnAssignment] {
    component ?? []
  }

  static func buildEither(first component: [ColumnAssignment]) -> [ColumnAssignment] {
    component
  }

  static func buildEither(second component: [ColumnAssignment]) -> [ColumnAssignment] {
    component
  }

  static func buildLimitedAvailability(_ component: [ColumnAssignment])
    -> [ColumnAssignment]
  {
    component
  }

  @available(*, unavailable, message: "a column is set once: write each 'set' on its own line")
  static func buildArray(_ components: [[ColumnAssignment]]) -> [ColumnAssignment] {
    []
  }

  @available(
    *, unavailable,
    message:
      "a block sets at least one column: to insert a row of only defaults, use insertDefaultValues()"
  )
  static func buildBlock() -> [ColumnAssignment] {
    []
  }
}
