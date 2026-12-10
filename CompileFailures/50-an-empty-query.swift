// An empty query.
// expected-error: a query starts with SELECT
// expected-error-count: 1

import SQL

func failure() {
  _ = Query {}
}
