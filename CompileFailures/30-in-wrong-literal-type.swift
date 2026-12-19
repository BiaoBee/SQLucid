// IN values have the column's type.
// expected-error: cannot convert value of type '[String]'
// expected-error: cannot convert value of type 'String' to expected element type

import SQLucid

func failure() {
  _ = age.isIn(["x"])
}
