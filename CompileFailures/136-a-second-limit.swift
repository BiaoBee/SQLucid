// A second LIMIT.
// expected-error: LIMIT comes last, after FROM, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    LIMIT(10)
    LIMIT(20)
  }
}
