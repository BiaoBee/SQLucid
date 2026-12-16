// excluded is the row an upsert tried to write: it exists only in onConflictUpdate's block.
// expected-error: expects 1 argument, but 2 were used in closure body

import SQLucid

func failure() {
  _ = User.update(where: User.id == 1) { old, excluded in .name(excluded.name) }
}
