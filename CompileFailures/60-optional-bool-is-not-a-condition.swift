// An optional Bool column is not a condition on its own.
// expected-error: only conditions go here

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    WHERE { User.flag }
  }
}
