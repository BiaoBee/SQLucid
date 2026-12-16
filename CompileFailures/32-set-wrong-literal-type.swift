// set takes the column's type.
// expected-error: cannot convert value of type 'String'

import SQLucid

func failure() {
  _ = age.set("x")
}
