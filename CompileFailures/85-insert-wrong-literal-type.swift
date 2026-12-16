// An insert value takes its column's type.
// expected-error: 'active' is a column of type Bool

import SQLucid

func failure() {
  // swift-format-ignore
  _ = User.insert {
    .id(1)
    .active("yes")
  }
}
