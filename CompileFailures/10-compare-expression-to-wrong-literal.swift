// An expression compares only with its own type.
// expected-error: operator function '=='

import SQL

func failure() {
  _ = name.upper() == 5
}
