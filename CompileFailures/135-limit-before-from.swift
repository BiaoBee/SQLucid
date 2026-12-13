// A LIMIT before FROM.
// expected-error: LIMIT comes last, after FROM, and only once
// expected-error-count: 1

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    LIMIT(10)
    FROM(User.self)
  }
}
