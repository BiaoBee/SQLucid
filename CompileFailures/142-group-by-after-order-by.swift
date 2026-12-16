// A GROUP_BY after ORDER_BY.
// expected-error: GROUP_BY comes after FROM, any JOIN and WHERE, before ORDER_BY, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT { COUNT(*) }
    FROM(User.self)
    ORDER_BY { User.name.ascending() }
    GROUP_BY { User.name }
  }
}
