// delete takes only a condition.
// expected-error: 'delete(where:)'

import SQL

func failure() {
  _ = table.delete(where: age)
}
