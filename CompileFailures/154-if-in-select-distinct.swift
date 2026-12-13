// SELECT_DISTINCT blocks do not accept if.
// expected-error: SELECT blocks can't use if, switch or for

import SQL

func failure(flag: Bool) {
  _ = Query {
    SELECT_DISTINCT {
      User.name
      if flag { User.id }
    }
    FROM(User.self)
  }
}
