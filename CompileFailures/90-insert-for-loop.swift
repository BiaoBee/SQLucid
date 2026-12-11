// An insert block can't use for.
// expected-error: a column is set once

import SQL

func failure(ids: [Int]) {
  _ = User.schema.insert {
    for value in ids { User.id.set(value) }
  }
}
