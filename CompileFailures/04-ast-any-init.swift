// AnySQLExpression can't be built from outside.
// expected-error: 'AnySQLExpression' initializer is inaccessible

import SQLucid

func failure() {
  _ = AnySQLExpression(age.sqlExpression.node)
}
