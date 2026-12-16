// delete's condition can't be nil.
// expected-error: 'nil' cannot be used

import SQLucid

func failure() {
  _ = User.delete(where: Bool.random() ? User.id > 1 : nil)  // error
}
