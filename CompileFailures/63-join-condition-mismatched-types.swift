// A JOIN condition between mismatched types.
// expected-error: '==' requires the types 'Int' and 'String' be equivalent

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    JOIN(Post.self) { User.id == Post.title }
  }
}
