// The remainder is for integers: SQLite would drop the fraction first.
// expected-error: operator function '%' requires

import SQLucid

func failure() {
  _ = score % 2
}
