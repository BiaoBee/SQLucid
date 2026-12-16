// A JOIN after ORDER_BY.
// expected-error: JOIN comes after FROM and before WHERE
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    ORDER_BY { User.name.ascending() }
    JOIN(Post.self) { User.id == Post.userId }
  }
}
