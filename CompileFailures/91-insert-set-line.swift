// A block takes leading-dot lines, not set.
// expected-error: write the column with a leading dot, such as '.name(value)'

import SQL

func failure() {
  _ = User.insert {
    .id(1)
    User.name.set("Ada")
  }
}
