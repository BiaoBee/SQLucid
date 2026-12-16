// A SELECT_DISTINCT without FROM.
// expected-error: a query needs a FROM clause after SELECT

import SQLucid

func failure() {
  _ = Query {
    SELECT_DISTINCT { User.name }
  }
}
