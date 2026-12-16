// Dividing by a column that is 0 is NULL, so the result needs a fallback in a NOT NULL column.
// expected-error: 'id' is a column of type Int

import SQLucid

func failure() {
  _ = User.update { old in .id(100 / old.id) }
}
