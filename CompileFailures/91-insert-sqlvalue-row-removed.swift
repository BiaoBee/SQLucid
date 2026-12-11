// Untyped inserts are removed.
// expected-error: expected argument type '() -> [ColumnAssignment]'

import SQL

func failure() {
  _ = table.insert([.integer(1)])
}
