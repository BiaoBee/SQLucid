// A join block can't use if, switch or for, so the join always has its ON.
// expected-error: JOIN blocks can't use if, switch or for, so the join always has its ON: put optional conditions in WHERE

import SQLucid

func failure(linked: Bool, id: Int?, ids: [Int]) {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    JOIN(Post.self) {
      User.id == Post.userId
      if let id { Post.id == id }  // error
    }
  }
  _ = Query {
    SELECT(*)
    FROM(User.self)
    LEFT_JOIN(Post.as("p")) {
      for id in ids { Post.as("p").id == id }  // error
    }
  }
  _ = Query {
    SELECT(*)
    FROM(User.self)
    JOIN(Post.self) {
      if linked { User.id == Post.userId } else { Post.id == 1 }  // error
    }
  }
}
