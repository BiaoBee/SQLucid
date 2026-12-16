// The excluded row is made by onConflictUpdate.
// expected-error: is inaccessible due to 'internal' protection level

import SQLucid

func failure() {
  _ = SQLExcludedRow<User>()
}
