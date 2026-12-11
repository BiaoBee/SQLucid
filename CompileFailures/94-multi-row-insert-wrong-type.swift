// Each row's values take their columns' types.
// expected-error: cannot convert value of type 'Int'

import SQL

func failure() {
  _ = User.schema.insert([1, 2]) { value in
    User.id.set(value)
    User.name.set(value)
  }
}
