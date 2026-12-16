// Adding NULL is always NULL, so nil is rejected.
// expected-error: 'nil' is not compatible with expected argument type

import SQLucid

func failure() {
  _ = parentId + nil
}
