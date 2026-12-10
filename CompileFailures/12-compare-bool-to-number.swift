// Bool is not numeric.
// expected-error: operator function '>'

import SQL

func failure() {
  _ = active > age
}
