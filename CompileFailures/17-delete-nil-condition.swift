// delete's condition can't be nil.
// expected-error: 'nil' cannot be used

import SQL

func failure() {
  _ = table.delete(where: Bool.random() ? age > 1 : nil)
}
