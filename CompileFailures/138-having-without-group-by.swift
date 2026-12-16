// A HAVING without GROUP_BY, which SQLite before 3.39 rejects.
// expected-error: HAVING comes right after GROUP_BY, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT { COUNT(*) }
    FROM(User.self)
    HAVING { COUNT(*) > 1 }
  }
}
