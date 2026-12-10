// NOT needs a condition.
// expected-error: '!'

import SQL

func failure() {
  _ = !name
}
