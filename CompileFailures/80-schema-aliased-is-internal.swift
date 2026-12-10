// TableSchema.aliased is internal.
// expected-error: 'aliased' is inaccessible

import SQL

func failure() {
  _ = User.schema.aliased("u")
}
