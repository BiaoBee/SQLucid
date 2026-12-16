// An update value from an expression takes its column's type.
// expected-error: 'name' is a column of type String

import SQLucid

func failure() {
  _ = User.update(where: User.id == 1) { .name(User.id) }
}
