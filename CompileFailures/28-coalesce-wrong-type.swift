// A COALESCE fallback has the column's type.
// expected-error: cannot convert value of type 'Int'

import SQLucid

func failure() {
  _ = name.coalesce(with: 1)
}
