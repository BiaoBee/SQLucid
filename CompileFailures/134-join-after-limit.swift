// A JOIN after LIMIT.
// expected-error: JOIN comes after FROM and before WHERE
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    LIMIT(10)
    JOIN(Post.self) { User.id == Post.userId }
  }
}
