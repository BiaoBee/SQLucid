// A NOT NULL column can't be set to nil.
// expected-error: 'nil' is not compatible with expected argument type 'String'

import SQLucid

func failure() {
  _ = name.set(nil)
}
