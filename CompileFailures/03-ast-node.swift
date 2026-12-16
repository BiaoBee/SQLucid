// An expression's AST can't be read.
// expected-error: 'node' is inaccessible

import SQLucid

func failure() {
  _ = (age > 1).node
}
