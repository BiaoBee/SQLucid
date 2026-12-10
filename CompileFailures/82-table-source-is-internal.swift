// TableSource is internal.
// expected-error: cannot find 'TableSource' in scope

import SQL

func failure() {
  _ = TableSource.self
}
