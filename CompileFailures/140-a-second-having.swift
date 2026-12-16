// A second HAVING.
// expected-error: HAVING comes right after GROUP_BY, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT { COUNT(*) }
    FROM(User.self)
    GROUP_BY { User.name }
    HAVING { COUNT(*) > 1 }
    HAVING { COUNT(*) > 1 }
  }
}
