// The .nullable flag is gone.
// expected-error: 'nullable' is unavailable

import SQL

func failure() {
  _ = ColumnFlag.nullable
}
