// An empty SELECT_DISTINCT block.
// expected-error: SELECT needs at least one column

import SQLucid

func failure() {
  _ = Query {
    SELECT_DISTINCT {}
    FROM(User.self)
  }
}
