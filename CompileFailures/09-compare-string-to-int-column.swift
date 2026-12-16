// Columns of different types don't compare.
// expected-error: operator function '=='

import SQLucid

func failure() {
  _ = name == age
}
