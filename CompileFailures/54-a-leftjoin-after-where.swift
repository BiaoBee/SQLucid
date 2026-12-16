// A LEFT_JOIN after WHERE.
// expected-error: LEFT_JOIN comes after FROM and before WHERE
// expected-error-count: 1

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    WHERE { User.active }
    LEFT_JOIN(Post.self) { User.id == Post.userId }
  }
}
