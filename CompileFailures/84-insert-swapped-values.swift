// An insert's values take their columns' types, so swapped values don't compile.
// expected-error: cannot convert value of type 'String' to expected argument type 'Int'

import SQL

func failure() {
  _ = User.schema.insert {
    User.id.set("Ada")
    User.name.set(1)
  }
}
