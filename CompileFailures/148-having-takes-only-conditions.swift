// A HAVING takes conditions: a count on its own is not one.
// expected-error: only conditions go here

import SQLucid

func failure() {
  _ = Query {
    SELECT { COUNT(*) }
    FROM(User.self)
    GROUP_BY { User.name }
    HAVING { COUNT(*) }
  }
}
