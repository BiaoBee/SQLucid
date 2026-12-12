// A JOIN before FROM.
// expected-error: JOIN comes after FROM and before WHERE
// expected-error-count: 1

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    JOIN(Post.self) { User.id == Post.userId }
    FROM(User.self)
  }
}
