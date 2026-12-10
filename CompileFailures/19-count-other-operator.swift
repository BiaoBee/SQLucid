// COUNT accepts only *.
// expected-error: '+'

import SQL

func failure() {
  _ = COUNT(+)
}
