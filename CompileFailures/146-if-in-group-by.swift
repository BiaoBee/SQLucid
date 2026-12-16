// GROUP_BY blocks do not accept if.
// expected-error: GROUP_BY blocks can't use if, switch or for

import SQLucid

func failure(flag: Bool) {
  _ = Query {
    SELECT { COUNT(*) }
    FROM(User.self)
    GROUP_BY {
      User.name
      if flag { User.active }
    }
  }
}
