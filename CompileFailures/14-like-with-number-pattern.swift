// A LIKE pattern must be text.
// expected-error: cannot convert value of type 'Column<Int>'

import SQLucid

func failure() {
  _ = name.like(age)
}
