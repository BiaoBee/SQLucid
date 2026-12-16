// A second WHERE.
// expected-error: WHERE comes right after FROM and any JOIN, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    WHERE { User.active }
    WHERE { User.active }
  }
}
