// Optional columns still compare only with their own type.
// expected-error: operator function '=='

import SQLucid

func failure() {
  _ = name == parentId
}
