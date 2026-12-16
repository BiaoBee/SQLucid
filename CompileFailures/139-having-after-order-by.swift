// A HAVING after ORDER_BY.
// expected-error: HAVING comes right after GROUP_BY, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT { COUNT(*) }
    FROM(User.self)
    GROUP_BY { User.name }
    ORDER_BY { User.name.ascending() }
    HAVING { COUNT(*) > 1 }
  }
}
