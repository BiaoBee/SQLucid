// An insert's values take their columns' types, so swapped values don't compile.
// expected-error: 'id' is a column of type Int

import SQLucid

func failure() {
  // swift-format-ignore
  _ = User.insert {
    .id("Ada")
    .name(1)
  }
}
