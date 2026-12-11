// A line can only set a column of the table being written.
// expected-error: has no member 'title'

import SQL

func failure() {
  _ = User.insert {
    .id(1)
    .title("x")
  }
}
