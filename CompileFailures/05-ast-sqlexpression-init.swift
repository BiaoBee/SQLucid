// SQLExpression can't be built from outside.
// expected-error: 'SQLExpression<Value>' initializer is inaccessible

import SQLucid

func failure() {
  _ = SQLExpression<Int>(age.sqlExpression.node)
}
