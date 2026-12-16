// Query's AST initializer is internal: the DSL's `Query { … }` is the only public one.
// expected-error: extraneous argument label 'from:'

import SQLucid

func failure() {
  _ = Query(from: table)
}
