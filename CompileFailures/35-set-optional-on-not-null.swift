// A NOT NULL column can't be set from an optional.
// expected-error: must be unwrapped

import SQLucid

func failure() {
  let value: String? = nil
  _ = name.set(value)
}
