// A whole clause cannot be conditional.
// expected-error: result builder 'QueryBuilder'

import SQL

func failure(flag: Bool) {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    if flag { WHERE { User.active } }
  }
}
