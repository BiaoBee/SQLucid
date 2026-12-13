// The remainder is for integers: SQLite would drop the fraction first.
// expected-error: operator function '%' requires

import SQL

func failure() {
  _ = score % 2
}
