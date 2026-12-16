// set takes an expression of the column's type.
// expected-error: 'set'

import SQLucid

func failure() {
  _ = age.set(name.upper())
}
