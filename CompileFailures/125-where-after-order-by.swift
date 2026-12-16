// A WHERE after ORDER_BY.
// expected-error: WHERE comes right after FROM and any JOIN, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    ORDER_BY { User.name.ascending() }
    WHERE { User.active }
  }
}
