// DeleteStatement's AST initializer is internal.
// expected-error: 'DeleteStatement' initializer is inaccessible

import SQL

func failure() {
  _ = DeleteStatement(table: table)
}
