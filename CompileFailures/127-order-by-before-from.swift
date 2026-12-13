// An ORDER_BY before FROM.
// expected-error: ORDER_BY comes after FROM, any JOIN and WHERE, before LIMIT, and only once
// expected-error-count: 1

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    ORDER_BY { User.name.ascending() }
    FROM(User.self)
  }
}
