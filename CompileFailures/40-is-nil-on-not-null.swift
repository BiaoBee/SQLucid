// IS NOT takes the column's own type, which isn't optional.
// expected-error: 'nil' is not compatible

import SQL

func failure() {
  _ = id.isNot(nil)
}
