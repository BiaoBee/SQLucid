// An insert takes values: it has no row to read a column from.
// expected-error: an insert takes values, not columns or expressions: it has no row to read them from

import SQLucid

func failure() {
  _ = User.insert { .id(1).name(User.name) }  // error
  _ = User.insert { .name(User.name.upper()) }  // error
  _ = User.insert([1]) { .id($0).email(User.name) }  // error
}
