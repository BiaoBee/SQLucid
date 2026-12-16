// The old row is made by update, under the table's own name.
// expected-error: is inaccessible due to 'internal' protection level

import SQLucid

func failure() {
  _ = SQLOldRow<User>()
}
