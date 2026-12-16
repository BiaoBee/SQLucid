// A table's Columns can't wrap a column of another table: its initializer is private.
// expected-error: is inaccessible due to 'private' protection level

import SQLucid

func failure() {
  _ = User.Columns(Post.title)
}
