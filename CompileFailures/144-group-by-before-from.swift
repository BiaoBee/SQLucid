// A GROUP_BY before FROM.
// expected-error: GROUP_BY comes after FROM, any JOIN and WHERE, before ORDER_BY, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT { COUNT(*) }
    GROUP_BY { User.name }
    FROM(User.self)
  }
}
