// A WHERE in a query without FROM.
// expected-error: WHERE comes after FROM and any JOIN, before ORDER_BY and LIMIT, and only once

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    WHERE { User.active }
  }
}
