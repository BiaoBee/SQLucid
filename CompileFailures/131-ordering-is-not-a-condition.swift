// A sort direction is not a condition.
// expected-error: no exact matches in call to static method

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    WHERE { User.name.ascending() }
  }
}
