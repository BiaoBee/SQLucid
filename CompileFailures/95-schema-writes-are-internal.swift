// Writes start from the table type: the TableSchema write methods are internal.
// expected-error: 'insert' is inaccessible due to 'internal' protection level

import SQLucid

func failure() {
  _ = User.schema.insert { User.id.set(1) }
}
