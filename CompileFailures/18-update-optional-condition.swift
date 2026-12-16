// update's condition can't be optional.
// expected-error: must be unwrapped

import SQLucid

func failure() {
  let condition: SQLExpression<Bool>? = nil
  _ = User.update(where: condition) { .name("x") }  // error
}
