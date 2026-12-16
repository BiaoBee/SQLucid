// The query chain's where is internal.
// expected-error: 'where' is inaccessible

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
  }.where(User.active)
}
