// A NULL in an IN list never matches.
// expected-error: 'nil' is not compatible

import SQLucid

func failure() {
  _ = email.isIn([nil])
}
