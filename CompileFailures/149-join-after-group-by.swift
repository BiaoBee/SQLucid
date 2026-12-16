// A JOIN after GROUP_BY.
// expected-error: JOIN comes after FROM and before WHERE
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT { COUNT(*) }
    FROM(User.self)
    GROUP_BY { User.name }
    JOIN(Post.self) { User.id == Post.userId }
  }
}
