// IN columns have the column's type.
// expected-error: 'isIn'

import SQLucid

func failure() {
  _ = age.isIn([name])
}
