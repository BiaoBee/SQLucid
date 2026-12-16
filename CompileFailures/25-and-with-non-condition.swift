// AND needs conditions.
// expected-error: '&&'

import SQLucid

func failure() {
  _ = active && age
}
