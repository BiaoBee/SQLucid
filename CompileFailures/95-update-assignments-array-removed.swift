// update takes a block of set lines, not an array.
// expected-error: incorrect argument labels in call (have 'assignments:where:'

import SQL

func failure() {
  _ = table.update(assignments: [age.set(1)], where: active)
}
