// Each line of an upsert sets a column.
// expected-error: each line sets a column

import SQLucid

func failure() {
  _ = User.insert { .id(1) }.onConflictUpdate { User.name }
}
