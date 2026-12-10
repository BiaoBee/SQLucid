// An alias's select is internal.
// expected-error: 'select' is inaccessible

import SQL

func failure() {
  _ = User.as("u").select([User.id])
}
