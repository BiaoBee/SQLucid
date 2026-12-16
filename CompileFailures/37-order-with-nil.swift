// Ordering with NULL never matches.
// expected-error: 'nil' is not compatible

import SQLucid

func failure() {
  _ = email > nil
}
