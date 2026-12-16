// Ordering takes the non-optional type.
// expected-error: must be unwrapped

import SQLucid

func failure() {
  let value: String? = "x"
  _ = email > value
}
