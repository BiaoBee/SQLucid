// An offset needs a limit, as in SQLite.
// expected-error: missing argument for parameter #1 in call
// expected-error-count: 1

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    LIMIT(offset: 40)
  }
}
