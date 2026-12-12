// A LEFT_JOIN before FROM.
// expected-error: LEFT_JOIN comes after FROM and before WHERE
// expected-error-count: 1

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    LEFT_JOIN(Post.self) { User.id == Post.userId }
    FROM(User.self)
  }
}
