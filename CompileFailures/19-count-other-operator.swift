// COUNT accepts only *.
// expected-error: '+'

import SQLucid

func failure() {
  _ = COUNT(+)
}
