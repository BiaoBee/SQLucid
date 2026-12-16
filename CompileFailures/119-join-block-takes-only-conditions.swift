// A join block takes conditions: a column on its own isn't one.
// expected-error: only conditions go here: compare the value, such as 'column == value'

import SQLucid

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    JOIN(Post.self) { Post.title }
  }
}
