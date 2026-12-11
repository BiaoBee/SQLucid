// Each line of an upsert sets a column.
// expected-error: each line sets a column

import SQL

func failure() {
  _ = User.schema.insert { User.id.set(1) }.onConflictUpdate { User.name.excluded }
}
