// A query whose WHERE comes before FROM.
// expected-error: WHERE comes right after FROM and any JOIN, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT { User.id }
    WHERE { User.active }
    FROM(User.self)
  }
}
