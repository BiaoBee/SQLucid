// Each line of an insert sets a column.
// expected-error: each line sets a column

import SQL

func failure() {
  _ = User.schema.insert {
    User.id.set(1)
    User.name
  }
}
