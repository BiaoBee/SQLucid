// An insert has no row before it, so its block takes no old row.
// expected-error: expects 0 arguments, but 1 was used in closure body

import SQL

func failure() {
  _ = User.insert { old in .name(old.name) }
}
