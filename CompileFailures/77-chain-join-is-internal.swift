// The query chain's join is internal.
// expected-error: 'join' is inaccessible

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
  }.join(Post.self, on: User.id == Post.userId)
}
