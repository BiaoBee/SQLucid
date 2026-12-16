// An empty GROUP_BY block.
// expected-error: GROUP_BY needs at least one column or expression

import SQLucid

func failure() {
  _ = Query {
    SELECT { COUNT(*) }
    FROM(User.self)
    GROUP_BY {}
  }
}
