// A NOT NULL column can't be set from an optional.
// expected-error: must be unwrapped

import SQL

func failure() {
  let value: String? = nil
  _ = name.set(value)
}
