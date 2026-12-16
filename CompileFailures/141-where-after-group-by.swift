// A WHERE after GROUP_BY.
// expected-error: WHERE comes right after FROM and any JOIN, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT { COUNT(*) }
    FROM(User.self)
    GROUP_BY { User.name }
    WHERE { User.active }
  }
}
