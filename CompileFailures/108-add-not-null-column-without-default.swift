// A NOT NULL column added to a table needs a default for its existing rows.
// expected-error: a NOT NULL column needs a value for the existing rows: pass it as default:

import SQL

func failure() {
  _ = User.schema.addColumn(Column<Int>(name: "score"))
}
