// A NULL in an IN list never matches.
// expected-error: 'nil' is not compatible

import SQL

func failure() {
  _ = email.isIn([nil])
}
