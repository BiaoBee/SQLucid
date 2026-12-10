// A LIKE pattern must be text.
// expected-error: cannot convert value of type 'Column<Int>'

import SQL

func failure() {
  _ = name.like(age)
}
