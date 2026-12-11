// Untyped multi-row inserts are removed.
// expected-error: extraneous argument labels 'columns:rows:'

import SQL

func failure() {
  _ = table.insert(columns: ["id"], rows: [[.integer(1)]])
}
