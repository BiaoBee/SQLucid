// An insert can't set a NOT NULL column from an optional.
// expected-error: value of optional type 'String?' must be unwrapped

import SQL

func failure(name: String?) {
  _ = User.schema.insert {
    User.id.set(1)
    User.name.set(name)
  }
}
