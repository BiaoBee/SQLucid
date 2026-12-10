// AST cases can't be reached.
// expected-error: has no member named 'Expression'

import SQL

func failure() {
  _ = SQL.Expression.column("a")
}
