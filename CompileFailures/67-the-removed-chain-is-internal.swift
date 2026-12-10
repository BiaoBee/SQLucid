// The removed chain is internal.
// expected-error: 'select' is inaccessible

import SQL

func failure() {
  _ = User.schema.select([User.id])
}
