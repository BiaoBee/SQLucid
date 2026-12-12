// An optional Bool column is not a condition on its own.
// expected-error: only conditions go here

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    WHERE { User.flag }
  }
}
