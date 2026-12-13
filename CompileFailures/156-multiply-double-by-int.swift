// Int and Double columns mix only through asDouble().
// expected-error: binary operator '*' cannot be applied

import SQL

func failure() {
  _ = score * age
}
