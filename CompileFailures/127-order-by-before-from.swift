// An ORDER_BY before FROM.
// expected-error: ORDER_BY comes after every clause but LIMIT, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    ORDER_BY { User.name.ascending() }
    FROM(User.self)
  }
}
