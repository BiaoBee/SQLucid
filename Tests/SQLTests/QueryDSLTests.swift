//
//  QueryDSLTests.swift
//  SQL
//

import SQL
import Testing

@Suite("Query DSL")
struct QueryDSLTests {
  @Schema(name: "users")
  struct User {
    @Column(.primaryKey) let id: Int
    @Column let name: String
    @Column let email: String?
    @Column let active: Bool
  }

  @Schema(name: "posts")
  struct Post {
    @Column(.primaryKey) let id: Int
    @Column(name: "user_id") let userId: Int
    @Column let title: String
  }

  private let renderer = SQLRenderer()

  @Test("The design's target query renders every clause in order")
  func testTargetQuery() {
    let post = Post.as("p")
    let search: String? = "A%"

    let query = Query {
      SELECT {
        User.id
        User.name.upper()
        post.title
      }
      FROM(User.self)
      JOIN(post) { User.id == post.userId }
      WHERE {
        User.active == true
        User.email != nil
        if let search { User.name.like(search) }
      }
    }

    #expect(
      renderer.render(query)
        == #"SELECT "users"."id", UPPER("users"."name"), "p"."title" FROM "users" INNER JOIN "posts" AS "p" ON ("users"."id" = "p"."user_id") WHERE ((("users"."active" = TRUE) AND ("users"."email" IS NOT NULL)) AND ("users"."name" LIKE 'A%'))"#
    )
  }

  @Test("SELECT(*) selects every column, and COUNT(*) counts rows")
  func testStar() {
    #expect(
      renderer.render(
        Query {
          SELECT(*)
          FROM(User.self)
        }) == #"SELECT * FROM "users""#)
    #expect(
      renderer.render(
        Query {
          SELECT { COUNT(*) }
          FROM(User.as("u"))
        })
        == #"SELECT COUNT(*) FROM "users" AS "u""#)
  }

  @Test("A WHERE whose lines are all skipped is left out")
  func testSkippedWhere() {
    let search: String? = nil
    let ids: [Int] = []

    let query = Query {
      SELECT { User.id }
      FROM(User.self)
      WHERE {
        if let search { User.name.like(search) }
        for id in ids { User.id != id }
      }
    }

    #expect(renderer.render(query) == #"SELECT "users"."id" FROM "users""#)
  }

  @Test("if/else, switch and for each contribute their lines")
  func testControlFlow() {
    func query(admin: Bool, ids: [Int]) -> Query {
      Query {
        SELECT { User.id }
        FROM(User.self)
        WHERE {
          if admin {
            User.active == true
          } else {
            User.id > 0
          }
          switch ids.count {
          case 0: User.email == nil
          default: User.email != nil
          }
          for id in ids { User.id != id }
        }
      }
    }

    #expect(
      renderer.render(query(admin: true, ids: []))
        == #"SELECT "users"."id" FROM "users" WHERE (("users"."active" = TRUE) AND ("users"."email" IS NULL))"#
    )
    #expect(
      renderer.render(query(admin: false, ids: [1, 2]))
        == #"SELECT "users"."id" FROM "users" WHERE (((("users"."id" > 0) AND ("users"."email" IS NOT NULL)) AND ("users"."id" <> 1)) AND ("users"."id" <> 2))"#
    )
  }

  @Test("OR joins its lines with OR, and NOT negates its lines joined with AND")
  func testGroups() {
    let query = Query {
      SELECT { User.id }
      FROM(User.self)
      WHERE {
        User.active == true
        OR {
          User.email == nil
          User.email.like("%@example.com")
        }
        NOT {
          User.id == 1
          User.name == "x"
        }
      }
    }

    #expect(
      renderer.render(query)
        == #"SELECT "users"."id" FROM "users" WHERE ((("users"."active" = TRUE) AND (("users"."email" IS NULL) OR ("users"."email" LIKE '%@example.com'))) AND (NOT (("users"."id" = 1) AND ("users"."name" = 'x'))))"#
    )
  }

  @Test("Groups nest, and if/else picks the lines of one branch")
  func testNestedGroups() {
    func query(strict: Bool) -> Query {
      Query {
        SELECT { User.id }
        FROM(User.self)
        WHERE {
          OR {
            if strict {
              User.active == true
            } else {
              User.id > 0
            }
            NOT { User.email == nil }
          }
        }
      }
    }

    #expect(
      renderer.render(query(strict: true))
        == #"SELECT "users"."id" FROM "users" WHERE (("users"."active" = TRUE) OR (NOT ("users"."email" IS NULL)))"#
    )
    #expect(
      renderer.render(query(strict: false))
        == #"SELECT "users"."id" FROM "users" WHERE (("users"."id" > 0) OR (NOT ("users"."email" IS NULL)))"#
    )
  }

  @Test(
    "A group whose lines are all skipped means what SQL means: OR is FALSE, NOT of no lines is FALSE"
  )
  func testSkippedGroups() {
    let names: [String] = []
    let banned: String? = nil

    func render(@PredicateBuilder _ conditions: () -> PredicateBuilder.Conditions) -> String {
      renderer.render(
        Query {
          SELECT { User.id }
          FROM(User.self)
          WHERE(conditions)
        })
    }

    // Like `IN ()`: no alternative matches.
    #expect(
      render {
        User.active == true
        OR { for name in names { User.name == name } }
      } == #"SELECT "users"."id" FROM "users" WHERE (("users"."active" = TRUE) AND FALSE)"#)

    // Like `NOT IN ()`: nothing is excluded.
    #expect(
      render { NOT { OR { for name in names { User.name == name } } } }
        == #"SELECT "users"."id" FROM "users" WHERE (NOT FALSE)"#)

    // The lines of a NOT are joined with AND, which is true when there are none, so NOT is false.
    #expect(
      render { NOT { if let banned { User.name == banned } } }
        == #"SELECT "users"."id" FROM "users" WHERE FALSE"#)

    // Putting the `if` outside makes the whole group optional instead.
    #expect(
      render {
        User.active == true
        if let banned { NOT { User.name == banned } }
      } == #"SELECT "users"."id" FROM "users" WHERE ("users"."active" = TRUE)"#)
  }

  @Test("JOIN and LEFT_JOIN repeat, and their lines are joined with AND")
  func testJoins() {
    let post = Post.as("p")

    let query = Query {
      SELECT {
        User.name
        Post.title
        post.title
      }
      FROM(User.self)
      JOIN(Post.self) { User.id == Post.userId }
      LEFT_JOIN(post) {
        User.id == post.userId
        post.id != Post.id
      }
    }

    #expect(
      renderer.render(query)
        == #"SELECT "users"."name", "posts"."title", "p"."title" FROM "users" INNER JOIN "posts" ON ("users"."id" = "posts"."user_id") LEFT JOIN "posts" AS "p" ON (("users"."id" = "p"."user_id") AND ("p"."id" <> "posts"."id"))"#
    )
  }

  @Test("Join blocks take if, for, OR and NOT, and keep the lines that aren't skipped")
  func testJoinConditions() {
    let title: String? = nil
    let ids = [1, 2]
    let post = Post.as("p")

    let query = Query {
      SELECT(*)
      FROM(User.self)
      JOIN(Post.self) {
        User.id == Post.userId
        if let title { Post.title == title }
        for id in ids { Post.id != id }
      }
      LEFT_JOIN(post) {
        User.id == post.userId
        if let title { post.title == title }
        OR {
          post.title == "a"
          NOT { post.id == 3 }
        }
      }
    }

    #expect(
      renderer.render(query)
        == #"SELECT * FROM "users" INNER JOIN "posts" ON ((("users"."id" = "posts"."user_id") AND ("posts"."id" <> 1)) AND ("posts"."id" <> 2)) LEFT JOIN "posts" AS "p" ON (("users"."id" = "p"."user_id") AND (("p"."title" = 'a') OR (NOT ("p"."id" = 3))))"#
    )
  }

  @Test("A join whose lines are all skipped stops instead of pairing every row")
  func testSkippedJoinConditionStops() async {
    let message = "JOIN needs at least one condition: every line of its block was skipped"

    let inner = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let linked = false
      _ = Query {
        SELECT(*)
        FROM(User.self)
        JOIN(Post.self) {
          if linked { User.id == Post.userId }
        }
      }
    }
    let innerError = String(decoding: inner?.standardErrorContent ?? [], as: UTF8.self)
    #expect(innerError.contains(message))

    let left = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let keys: [Int] = []
      _ = Query {
        SELECT(*)
        FROM(User.self)
        LEFT_JOIN(Post.as("p")) {
          for key in keys { Post.as("p").id == key }
        }
      }
    }
    let leftError = String(decoding: left?.standardErrorContent ?? [], as: UTF8.self)
    #expect(leftError.contains(message))
  }

  @Test("FROM takes an alias")
  func testFromAlias() {
    let user = User.as("u")

    let query = Query {
      SELECT { user.name }
      FROM(user)
      WHERE { user.active }
    }

    #expect(
      renderer.render(query)
        == #"SELECT "u"."name" FROM "users" AS "u" WHERE "u"."active""#)
  }
}
