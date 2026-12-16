// IS NOT takes the column's own type.
// expected-error: cannot convert value of type 'String'

import SQLucid

func failure() {
  _ = id.isNot("x")
}
