// InsertStatement's untyped initializer is internal.
// expected-error: initializer is inaccessible due to 'internal' protection level

import SQLucid

func failure() {
  _ = InsertStatement(table: table, columns: ["id"], rows: [[.integer(1)]])
}
