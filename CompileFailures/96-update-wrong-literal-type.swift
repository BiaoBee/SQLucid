// An update value takes its column's type.
// expected-error: cannot convert value of type 'String'

import SQL

func failure() {
  _ = table.update(where: active) { age.set("x") }
}
