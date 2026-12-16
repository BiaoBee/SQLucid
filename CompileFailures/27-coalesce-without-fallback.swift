// COALESCE needs a fallback.
// expected-error: missing argument for parameter 'with'

import SQLucid

func failure() {
  _ = name.coalesce()
}
