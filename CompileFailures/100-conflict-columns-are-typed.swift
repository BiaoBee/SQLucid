// Conflict targets are columns of the table, not strings.
// expected-error: cannot convert value of type 'String' to expected element type

import SQL

func failure() {
  _ = User.insert { .id(1) }.onConflictDoNothing(columns: ["id"])
}
