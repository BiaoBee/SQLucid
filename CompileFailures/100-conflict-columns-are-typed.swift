// Conflict targets are the table's columns, written with a leading dot, not strings.
// expected-error: cannot convert value of type 'String' to expected argument type 'User.Columns'

import SQLucid

func failure() {
  _ = User.insert { .id(1) }.onConflictDoNothing(columns: "id")
}
