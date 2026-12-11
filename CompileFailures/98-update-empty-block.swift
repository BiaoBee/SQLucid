// An empty update block doesn't compile.
// expected-error: a block sets at least one column

import SQL

func failure() {
  _ = table.update(where: active) {}
}
