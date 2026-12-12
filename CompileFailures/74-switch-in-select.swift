// SELECT blocks do not accept switch.
// expected-error: SELECT blocks can't use if, switch or for

import SQL

func failure(flag: Bool) {
  _ = Query {
    SELECT {
      switch flag {
      case true: User.id
      case false: User.name
      }
    }
    FROM(User.self)
  }
}
