// An insert value takes its column's type.
// expected-error: cannot convert value of type 'String'

import SQL

func failure() {
  _ = User.schema.insert {
    User.id.set(1)
    User.active.set("yes")
  }
}
