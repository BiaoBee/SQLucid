// delete takes only a condition.
// expected-error: static method 'delete(where:)' requires the types

import SQLucid

func failure() {
  _ = User.delete(where: User.id)
}
