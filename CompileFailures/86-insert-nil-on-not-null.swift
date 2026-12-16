// An insert can't set a NOT NULL column to nil.
// expected-error: 'nil' is not compatible with expected argument type 'String'

import SQLucid

func failure() {
  // swift-format-ignore
  _ = User.insert {
    .id(1)
    .name(nil)
  }
}
