// An alias's select is internal.
// expected-error: 'select' is inaccessible

import SQLucid

func failure() {
  _ = User.as("u").select([User.id])
}
