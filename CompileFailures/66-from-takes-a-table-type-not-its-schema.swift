// FROM takes a table type, not its schema.
// expected-error: conform to 'SQLTableAlias'

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.schema)
  }
}
