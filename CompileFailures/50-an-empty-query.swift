// An empty query.
// expected-error: a query starts with SELECT
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {}
}
