// Columns of different types don't compare.
// expected-error: operator function '=='

import SQL

func failure() {
  _ = name == age
}
