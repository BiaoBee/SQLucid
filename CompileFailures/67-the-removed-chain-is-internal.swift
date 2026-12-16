// The removed chain is internal.
// expected-error: 'select' is inaccessible

import SQLucid

func failure() {
  _ = User.schema.select([User.id])
}
