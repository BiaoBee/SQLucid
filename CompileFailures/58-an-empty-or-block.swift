// An empty OR block.
// expected-error: a condition block needs at least one condition

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    WHERE { OR {} }
  }
}
