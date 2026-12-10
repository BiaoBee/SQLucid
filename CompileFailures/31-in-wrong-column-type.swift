// IN columns have the column's type.
// expected-error: 'isIn'

import SQL

func failure() {
  _ = age.isIn([name])
}
