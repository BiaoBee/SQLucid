// The remainder is for integers: SQLite would drop the fraction first.
// expected-error: the remainder is for Int and Int64

import SQLucid

func failure() {
  _ = score % 2
}
