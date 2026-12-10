// WHERE takes only a condition.
// expected-error: 'where'

import SQL

func failure() {
  _ = table.select().where(name)
}
