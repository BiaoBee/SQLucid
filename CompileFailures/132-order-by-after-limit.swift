// An ORDER_BY after LIMIT.
// expected-error: ORDER_BY comes after every clause but LIMIT, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    LIMIT(10)
    ORDER_BY { User.id.ascending() }
  }
}
