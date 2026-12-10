// AND needs conditions.
// expected-error: '&&'

import SQL

func failure() {
  _ = active && age
}
