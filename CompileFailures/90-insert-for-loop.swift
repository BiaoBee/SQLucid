// An insert block can't use for.
// expected-error: a column is set once

import SQLucid

func failure(ids: [Int]) {
  _ = User.insert {
    for value in ids {
      .id(value)
    }
  }
}
