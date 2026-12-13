// An empty ORDER_BY block.
// expected-error: ORDER_BY needs at least one line

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    ORDER_BY {}
  }
}
