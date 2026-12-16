// Bool is not numeric.
// expected-error: operator function '>'

import SQLucid

func failure() {
  _ = active > age
}
