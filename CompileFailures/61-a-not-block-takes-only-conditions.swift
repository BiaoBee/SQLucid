// A NOT block takes only conditions.
// expected-error: only conditions go here

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    WHERE { NOT { User.id } }
  }
}
