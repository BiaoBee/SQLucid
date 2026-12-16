// A query without FROM.
// expected-error: a query needs a FROM clause after SELECT

import SQLucid

func failure() {
  _ = Query { SELECT { User.id } }
}
