// An index takes at least one column, and the table's columns rather than strings.
// expected-error: cannot convert value of type 'String' to expected argument type 'User.Columns'

import SQLucid

func failure() {
  _ = User.index(name: "i", columns: "name")
}
