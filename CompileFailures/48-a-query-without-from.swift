// A query without FROM.
// expected-error: a query needs a FROM clause after SELECT

import SQL

func failure() {
  _ = Query { SELECT { User.id } }
}
