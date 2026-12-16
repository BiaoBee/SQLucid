// The query chain's leftJoin is internal.
// expected-error: 'leftJoin' is inaccessible

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
  }.leftJoin(Post.self, on: User.id == Post.userId)
}
