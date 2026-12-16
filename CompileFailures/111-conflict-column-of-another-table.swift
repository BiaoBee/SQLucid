// A conflict target takes only the inserted table's columns.
// expected-error: type 'User.Columns' has no member 'userId'

import SQLucid

func failure() {
  _ = User.insert { .id(1) }.onConflictUpdate(columns: .userId) { .name("x") }
}
