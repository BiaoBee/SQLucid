// SELECT blocks do not accept for.
// expected-error: SELECT blocks can't use if, switch or for

import SQLucid

func failure(ids: [Int]) {
  _ = Query {
    SELECT { for _ in ids { User.id } }
    FROM(User.self)
  }
}
