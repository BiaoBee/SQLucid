// An ORDER_BY after LIMIT.
// expected-error: ORDER_BY comes after FROM, any JOIN and WHERE, before LIMIT, and only once
// expected-error-count: 1

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    LIMIT(10)
    ORDER_BY { User.id.ascending() }
  }
}
