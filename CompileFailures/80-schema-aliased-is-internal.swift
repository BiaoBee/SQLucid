// TableSchema.aliased is internal.
// expected-error: 'aliased' is inaccessible

import SQLucid

func failure() {
  _ = User.schema.aliased("u")
}
