// A SELECT after FROM.
// expected-error: SELECT comes first, and only once
// expected-error-count: 1

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    SELECT(*)
  }
}
