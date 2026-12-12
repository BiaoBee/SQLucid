// An empty JOIN condition.
// expected-error: a condition block needs at least one condition

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    JOIN(Post.self) {}
  }
}
