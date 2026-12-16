// A second SELECT.
// expected-error: SELECT comes first, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT { User.id }
    SELECT { User.name }
    FROM(User.self)
  }
}
