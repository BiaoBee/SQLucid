// COALESCE needs a fallback.
// expected-error: missing argument for parameter 'with'

import SQL

func failure() {
  _ = name.coalesce()
}
