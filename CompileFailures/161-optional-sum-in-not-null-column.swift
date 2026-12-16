// A sum with an optional side is optional.
// expected-error: 'id' is a column of type Int

import SQLucid

func failure() {
  _ = User.update { .id(parentId + 1) }
}
