// AST cases can't be reached.
// expected-error: has no member named 'Expression'

import SQLucid

func failure() {
  _ = SQLucid.Expression.column("a")
}
