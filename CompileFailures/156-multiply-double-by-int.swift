// Int and Double columns mix only through asDouble().
// expected-error: binary operator '*' cannot be applied

import SQLucid

func failure() {
  _ = score * age
}
