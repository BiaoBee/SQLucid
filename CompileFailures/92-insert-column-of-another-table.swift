// A line can only set a column of the table being written.
// expected-error: has no member 'title'

import SQLucid

func failure() {
  // swift-format-ignore
  _ = User.insert {
    .id(1)
    .title("x")
  }
}
