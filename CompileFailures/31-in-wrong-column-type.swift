// IN columns have the column's type.
// expected-error: 'isIn'
// expected-error: cannot convert value of type 'Column<String>' to expected element type

import SQLucid

func failure() {
  _ = age.isIn([name])
}
