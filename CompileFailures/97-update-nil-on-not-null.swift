// An update can't set a NOT NULL column to nil.
// expected-error: 'nil' is not compatible with expected argument type 'String'

import SQLucid

func failure() {
  _ = User.update(where: User.id == 1) { .name(nil) }
}
