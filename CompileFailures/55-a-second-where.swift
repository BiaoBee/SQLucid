// A second WHERE.
// expected-error: WHERE comes after FROM and any JOIN, before ORDER_BY and LIMIT, and only once
// expected-error-count: 1

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    WHERE { User.active }
    WHERE { User.active }
  }
}
