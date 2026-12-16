// A conflict target is written with a leading dot, so a column of any table doesn't fit it.
// expected-error: cannot convert value of type 'Column<String>' to expected argument type 'User.Columns'

import SQLucid

func failure() {
  _ = User.insert { .id(1) }.onConflictDoNothing(columns: Post.title)
}
