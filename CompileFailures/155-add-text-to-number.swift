// Arithmetic takes numbers, not text.
// expected-error: binary operator '+' cannot be applied

import SQL

func failure() {
  _ = User.id + User.name
}
