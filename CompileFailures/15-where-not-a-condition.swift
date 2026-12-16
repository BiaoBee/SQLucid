// WHERE takes only a condition.
// expected-error: only conditions go here

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    WHERE { User.name }
  }
}
