// An update value takes its column's type.
// expected-error: 'id' is a column of type Int

import SQL

func failure() {
  _ = User.update(where: User.id == 1) { .id("x") }
}
