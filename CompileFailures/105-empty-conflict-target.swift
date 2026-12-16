// A conflict target takes at least one column, so an empty one can't be written.
// expected-error: cannot convert value of type '[Any]' to expected argument type 'User.Columns'

import SQLucid

func failure() {
  _ = User.insert { .id(1) }.onConflictDoNothing(columns: [])
}
