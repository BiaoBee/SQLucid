// Each line of an insert sets a column.
// expected-error: each line sets a column, such as '.name(value)'

import SQLucid

func failure() {
  _ = User.insert {
    .id(1)
    User.name
  }
}
