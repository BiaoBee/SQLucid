// A SELECT_DISTINCT after SELECT: a query has one or the other.
// expected-error: SELECT_DISTINCT comes first, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT { User.id }
    SELECT_DISTINCT { User.name }
    FROM(User.self)
  }
}
