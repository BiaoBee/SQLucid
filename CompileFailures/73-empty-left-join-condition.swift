// An empty LEFT_JOIN condition.
// expected-error: a condition block needs at least one condition

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    LEFT_JOIN(Post.self) {}
  }
}
