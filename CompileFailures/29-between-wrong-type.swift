// BETWEEN bounds have the column's type.
// expected-error: 'between'

import SQLucid

func failure() {
  _ = age.between(name, name)
}
