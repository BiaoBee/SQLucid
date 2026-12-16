// ALTER TABLE is made by the TableSchema methods, so ADD COLUMN can't skip their checks.
// expected-error: is inaccessible due to 'internal' protection level

import SQLucid

func failure() {
  _ = AlterTableStatement(tableName: "users", operation: .addColumn(Column<Int>(name: "score")))
}
