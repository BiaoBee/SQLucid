// LIKE needs text.
// expected-error: 'like'

import SQLucid

func failure() {
  _ = age.like("x")
}
