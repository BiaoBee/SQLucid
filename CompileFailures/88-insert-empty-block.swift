// An empty insert block doesn't compile: insertDefaultValues() inserts a row of defaults.
// expected-error: a block sets at least one column: to insert a row of only defaults, use insertDefaultValues()

import SQL

func failure() {
  _ = User.schema.insert {}
}
