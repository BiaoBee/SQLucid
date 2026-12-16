// A number is not a condition.
// expected-error: requires the types

import SQLucid

func failure() {
  _ = User.delete(where: User.id + 1)
}
