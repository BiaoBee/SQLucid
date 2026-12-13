// A WHERE in a query without FROM.
// expected-error: WHERE comes right after FROM and any JOIN, and only once

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    WHERE { User.active }
  }
}
