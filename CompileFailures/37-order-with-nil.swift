// Ordering with NULL never matches.
// expected-error: 'nil' is not compatible

import SQL

func failure() {
  _ = email > nil
}
