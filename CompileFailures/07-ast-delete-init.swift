// DeleteStatement's AST initializer is internal.
// expected-error: 'DeleteStatement' initializer is inaccessible

import SQLucid

func failure() {
  _ = DeleteStatement(table: table)
}
