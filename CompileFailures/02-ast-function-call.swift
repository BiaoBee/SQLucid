// The function-call AST can't be built.
// expected-error: cannot find 'SQLFunctionCall' in scope

import SQLucid

func failure() {
  _ = SQLFunctionCall(name: .lower, arguments: [])
}
