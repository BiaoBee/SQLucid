// Int and Int64 don't mix, as in Swift: convert one side.
// expected-error: binary operator '+' cannot be applied

import SQLucid

let big = Column<Int64>(name: "big")

func failure() {
  _ = big + age
}
