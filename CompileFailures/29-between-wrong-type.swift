// BETWEEN bounds have the column's type.
// expected-error: 'between'

import SQL

func failure() {
  _ = age.between(name, name)
}
