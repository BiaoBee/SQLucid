// An update can't set a NOT NULL column to nil.
// expected-error: 'nil' is not compatible with expected argument type 'String'

import SQL

func failure() {
  _ = User.schema.update(where: User.id == 1) { User.name.set(nil) }
}
