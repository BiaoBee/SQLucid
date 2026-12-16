// An insert can't set a NOT NULL column from an optional: the column names its type.
// expected-error: 'name' is a column of type String

import SQLucid

func failure(name: String?) {
  // swift-format-ignore
  _ = User.insert {
    .id(1)
    .name(name)
  }
}
