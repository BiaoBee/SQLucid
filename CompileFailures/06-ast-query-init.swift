// Query's AST initializer is internal.
// expected-error: 'Query' initializer is inaccessible

import SQL

func failure() {
  _ = Query(from: table)
}
