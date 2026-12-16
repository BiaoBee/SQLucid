// A SELECT_DISTINCT after FROM.
// expected-error: SELECT_DISTINCT comes first, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    SELECT_DISTINCT { User.name }
  }
}
