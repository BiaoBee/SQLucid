// WHERE takes only a condition.
// expected-error: only conditions go here

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    WHERE { User.name }
  }
}
