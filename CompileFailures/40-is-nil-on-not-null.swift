// IS NOT takes the column's own type, which isn't optional.
// expected-error: 'nil' is not compatible

import SQLucid

func failure() {
  _ = id.isNot(nil)
}
