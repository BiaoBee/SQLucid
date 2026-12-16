// A second GROUP_BY.
// expected-error: GROUP_BY comes after FROM, any JOIN and WHERE, before ORDER_BY, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT { COUNT(*) }
    FROM(User.self)
    GROUP_BY { User.name }
    GROUP_BY { User.active }
  }
}
