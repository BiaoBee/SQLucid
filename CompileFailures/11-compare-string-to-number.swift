// Mixed numeric comparisons don't extend to text.
// expected-error: operator function '<'

import SQLucid

func failure() {
  _ = name < age
}
