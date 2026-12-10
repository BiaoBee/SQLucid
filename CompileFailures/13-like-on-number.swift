// LIKE needs text.
// expected-error: 'like'

import SQL

func failure() {
  _ = age.like("x")
}
