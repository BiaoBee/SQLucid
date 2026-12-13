// Dividing by 0 is NULL, so a quotient needs a fallback in a NOT NULL column.
// expected-error: 'id' is a column of type Int

import SQL

func failure() {
  _ = User.update { old in .id(old.id / 2) }
}
