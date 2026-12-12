// A query whose WHERE comes before FROM.
// expected-error: WHERE comes after FROM and any JOIN
// expected-error-count: 1

import SQL

func failure() {
  _ = Query {
    SELECT { User.id }
    WHERE { User.active }
    FROM(User.self)
  }
}
