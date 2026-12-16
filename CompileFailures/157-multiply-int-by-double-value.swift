// An Int column takes Int values.
// expected-error: binary operator '*' cannot be applied

import SQLucid

func failure() {
  _ = age * 1.5
}
