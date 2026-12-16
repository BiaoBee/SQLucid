// Each row's values take their columns' types.
// expected-error: 'name' is a column of type String

import SQLucid

func failure() {
  // swift-format-ignore
  _ = User.insert([1, 2]) { value in
    .id(value)
    .name(value)
  }
}
