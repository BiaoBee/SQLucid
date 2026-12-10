// A LIKE pattern must be text.
// expected-error: 'like'

import SQL

func failure() {
  _ = name.like(age)
}
