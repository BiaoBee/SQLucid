// A query that starts with FROM.
// expected-error: a query starts with SELECT

import SQL

func failure() {
  _ = Query {
    FROM(User.self)
    SELECT { User.id }
  }
}
