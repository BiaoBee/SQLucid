// The query chain's selecting is internal.
// expected-error: 'selecting' is inaccessible

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
  }.selecting([User.id])
}
