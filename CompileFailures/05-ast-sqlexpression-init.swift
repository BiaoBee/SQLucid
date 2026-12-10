// SQLExpression can't be built from outside.
// expected-error: 'SQLExpression<Value>' initializer is inaccessible

import SQL

func failure() {
  _ = SQLExpression<Int>(age.sqlExpression.node)
}
