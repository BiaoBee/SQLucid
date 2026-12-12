// SELECT star takes only the star operator.
// expected-error: requires that 'SQLStar' conform

import SQL

func failure() {
  _ = Query {
    SELECT(+)
    FROM(User.self)
  }
}
