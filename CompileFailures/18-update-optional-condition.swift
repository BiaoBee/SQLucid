// update's condition can't be optional.
// expected-error: must be unwrapped

import SQL

func failure() {
  let condition: SQLExpression<Bool>? = nil
  _ = table.update(assignments: [age.set(1)], where: condition)
}
