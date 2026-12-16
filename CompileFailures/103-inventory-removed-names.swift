// The declarations removed from the public API are gone. Each line ending in `// error` must
// report an error on that line.
// expected-error: cannot find 'SelectBuilder' in scope

import SQLucid

func removed(insert: InsertStatement<User>) {
  _ = Select.self  // error
  _ = Columns.self  // error
  _ = From.self  // error
  _ = Where.self  // error
  _ = SelectClause.self  // error
  _ = SelectClauseConvertible.self  // error
  _ = SelectBuilder.self  // error
  _ = UpdateAssignment.self  // error
  _ = User.id.countAll()  // error
  _ = User.id.expression  // error
  _ = User.name.set(nil as String?)  // error
  _ = User.email.nullable  // error
  _ = User.name.notNull  // error
  _ = User.name.aliased("n")  // error
  _ = insert.onConflictDoNothing(columns: ["id"])  // error
}
