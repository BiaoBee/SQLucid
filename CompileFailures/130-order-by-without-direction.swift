// An ORDER_BY line says which way to sort.
// expected-error: ORDER_BY lines need a direction

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    ORDER_BY { User.name }
  }
}
