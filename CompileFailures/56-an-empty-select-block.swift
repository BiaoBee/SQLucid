// An empty SELECT block.
// expected-error: SELECT needs at least one column

import SQLucid

func failure() {
  _ = Query {
    SELECT {}
    FROM(User.self)
  }
}
