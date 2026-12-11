// An insert can't set a NOT NULL column to nil.
// expected-error: 'nil' is not compatible with expected argument type 'String'

import SQL

func failure() {
  _ = User.insert {
    .id(1)
    .name(nil)
  }
}
