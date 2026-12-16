// GROUP_BY blocks do not accept for.
// expected-error: GROUP_BY blocks can't use if, switch or for

import SQLucid

func failure(columns: [Column<String>]) {
  _ = Query {
    SELECT { COUNT(*) }
    FROM(User.self)
    GROUP_BY {
      for column in columns { column }
    }
  }
}
