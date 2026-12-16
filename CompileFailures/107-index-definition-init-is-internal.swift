// An index is made by TableSchema.index, so it can't be built without columns.
// expected-error: is inaccessible due to 'internal' protection level

import SQLucid

func failure() {
  _ = IndexDefinition(name: "i", tableName: "users", columns: [])
}
