// Optional columns still compare only with their own type.
// expected-error: operator function '=='

import SQL

func failure() {
  _ = name == parentId
}
