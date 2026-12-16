// The .nullable flag is gone.
// expected-error: 'nullable' is unavailable

import SQLucid

func failure() {
  _ = ColumnFlag.nullable
}
