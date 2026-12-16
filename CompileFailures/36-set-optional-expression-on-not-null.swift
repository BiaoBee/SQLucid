// A NOT NULL column can't be set from an optional expression.
// expected-error: 'set'

import SQLucid

func failure() {
  _ = age.set(age.max())
}
