// An index takes only its own table's columns.
// expected-error: type 'User.Columns' has no member 'title'

import SQLucid

func failure() {
  _ = User.index(name: "i", columns: .title)
}
