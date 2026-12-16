// An insert of defaults has no ON CONFLICT: SQLite doesn't allow an upsert after DEFAULT VALUES.
// expected-error: has no member 'onConflictDoNothing'

import SQLucid

func failure() {
  _ = User.insertDefaultValues().onConflictDoNothing()
}
