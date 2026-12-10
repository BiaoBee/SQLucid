// ABS needs a signed number.
// expected-error: 'abs()'

import SQL

func failure() {
  _ = name.abs()
}
