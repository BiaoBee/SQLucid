// Mixed numeric comparisons don't extend to text.
// expected-error: operator function '<'

import SQL

func failure() {
  _ = name < age
}
