// The excluded row is made by onConflictUpdate.
// expected-error: is inaccessible due to 'internal' protection level

import SQL

func failure() {
  _ = SQLExcludedRow<User>()
}
