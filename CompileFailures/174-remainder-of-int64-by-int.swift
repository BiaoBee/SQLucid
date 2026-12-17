// Int and Int64 don't mix in a remainder either.
// expected-error: operator function '%' requires the types

import SQLucid

let big = Column<Int64>(name: "big")

func failure() {
  _ = big % age
}
