// TableSource is internal.
// expected-error: cannot find 'TableSource' in scope

import SQLucid

func failure() {
  _ = TableSource.self
}
