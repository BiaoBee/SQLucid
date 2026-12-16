// A second ORDER_BY.
// expected-error: ORDER_BY comes after every clause but LIMIT, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    ORDER_BY { User.name.ascending() }
    ORDER_BY { User.id.descending() }
  }
}
