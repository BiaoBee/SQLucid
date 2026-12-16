// A WHERE after LIMIT.
// expected-error: WHERE comes right after FROM and any JOIN, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    LIMIT(10)
    WHERE { User.active }
  }
}
