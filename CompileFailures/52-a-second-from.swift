// A second FROM.
// expected-error: FROM comes right after SELECT, and only once
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT { User.id }
    FROM(User.self)
    FROM(Post.self)
  }
}
