// An aggregate is optional, since it is NULL over no rows.
// expected-error: cannot assign value of type 'SQLExpression<Int?>'

import SQLucid

func failure() {
  let _: SQLExpression<Int> = age.sum()
}
