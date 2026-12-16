//
//  QueryDSLTests.swift
//  SQLucid
//

import SQLucid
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

  @Test("A query with joins and conditions renders every clause in order")
  func testTargetQuery() throws {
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
      try renderer.renderInline(query)
        == #"SELECT "users"."id", UPPER("users"."name"), "p"."title" FROM "users" INNER JOIN "posts" AS "p" ON ("users"."id" = "p"."user_id") WHERE ((("users"."active" = TRUE) AND ("users"."email" IS NOT NULL)) AND ("users"."name" LIKE 'A%'))"#
    )
  }

  @Test("SELECT(*) selects every column, and COUNT(*) counts rows")
  func testStar() throws {
    #expect(
      try renderer.renderInline(
        Query {
          SELECT(*)
          FROM(User.self)
        }) == #"SELECT * FROM "users""#)
    #expect(
      try renderer.renderInline(
        Query {
          SELECT { COUNT(*) }
          FROM(User.as("u"))
        })
        == #"SELECT COUNT(*) FROM "users" AS "u""#)
  }

  @Test("A WHERE whose lines are all skipped is left out")
  func testSkippedWhere() throws {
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

    #expect(try renderer.renderInline(query) == #"SELECT "users"."id" FROM "users""#)
  }

  @Test("if/else, switch and for each contribute their lines")
  func testControlFlow() throws {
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
      try renderer.renderInline(query(admin: true, ids: []))
        == #"SELECT "users"."id" FROM "users" WHERE (("users"."active" = TRUE) AND ("users"."email" IS NULL))"#
    )
    #expect(
      try renderer.renderInline(query(admin: false, ids: [1, 2]))
        == #"SELECT "users"."id" FROM "users" WHERE ((("users"."id" > 0) AND ("users"."email" IS NOT NULL)) AND (("users"."id" <> 1) AND ("users"."id" <> 2)))"#
    )
  }

  @Test("OR joins its lines with OR, and NOT negates its lines joined with AND")
  func testGroups() throws {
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
      try renderer.renderInline(query)
        == #"SELECT "users"."id" FROM "users" WHERE ((("users"."active" = TRUE) AND (("users"."email" IS NULL) OR ("users"."email" LIKE '%@example.com'))) AND (NOT (("users"."id" = 1) AND ("users"."name" = 'x'))))"#
    )
  }

  @Test("Groups nest, and if/else picks the lines of one branch")
  func testNestedGroups() throws {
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
      try renderer.renderInline(query(strict: true))
        == #"SELECT "users"."id" FROM "users" WHERE (("users"."active" = TRUE) OR (NOT ("users"."email" IS NULL)))"#
    )
    #expect(
      try renderer.renderInline(query(strict: false))
        == #"SELECT "users"."id" FROM "users" WHERE (("users"."id" > 0) OR (NOT ("users"."email" IS NULL)))"#
    )
  }

  @Test(
    "A group whose lines are all skipped means what SQL means: OR is FALSE, NOT of no lines is FALSE"
  )
  func testSkippedGroups() throws {
    let names: [String] = []
    let banned: String? = nil

    func render(@PredicateBuilder _ conditions: () -> PredicateBuilder.Conditions) throws -> String
    {
      try renderer.renderInline(
        Query {
          SELECT { User.id }
          FROM(User.self)
          WHERE(conditions)
        })
    }

    // Like `IN ()`: no alternative matches.
    #expect(
      try render {
        User.active == true
        OR { for name in names { User.name == name } }
      } == #"SELECT "users"."id" FROM "users" WHERE (("users"."active" = TRUE) AND FALSE)"#)

    // Like `NOT IN ()`: nothing is excluded.
    #expect(
      try render { NOT { OR { for name in names { User.name == name } } } }
        == #"SELECT "users"."id" FROM "users" WHERE (NOT FALSE)"#)

    // The lines of a NOT are joined with AND, which is true when there are none, so NOT is false.
    #expect(
      try render { NOT { if let banned { User.name == banned } } }
        == #"SELECT "users"."id" FROM "users" WHERE FALSE"#)

    // Putting the `if` outside makes the whole group optional instead.
    #expect(
      try render {
        User.active == true
        if let banned { NOT { User.name == banned } }
      } == #"SELECT "users"."id" FROM "users" WHERE ("users"."active" = TRUE)"#)
  }

  @Test("JOIN and LEFT_JOIN repeat, and their lines are joined with AND")
  func testJoins() throws {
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
      try renderer.renderInline(query)
        == #"SELECT "users"."name", "posts"."title", "p"."title" FROM "users" INNER JOIN "posts" ON ("users"."id" = "posts"."user_id") LEFT JOIN "posts" AS "p" ON (("users"."id" = "p"."user_id") AND ("p"."id" <> "posts"."id"))"#
    )
  }

  @Test("Join blocks take conditions, OR and NOT, and an OR inside one can use if and for")
  func testJoinConditions() throws {
    let title: String? = nil
    let ids = [1, 2]
    let post = Post.as("p")

    let query = Query {
      SELECT(*)
      FROM(User.self)
      JOIN(Post.self) {
        User.id == Post.userId
        Post.id != 0
      }
      LEFT_JOIN(post) {
        User.id == post.userId
        OR {
          post.title == "a"
          if let title { post.title == title }
          for id in ids { post.id == id }
          NOT { post.id == 3 }
        }
      }
    }

    #expect(
      try renderer.renderInline(query)
        == #"SELECT * FROM "users" INNER JOIN "posts" ON (("users"."id" = "posts"."user_id") AND ("posts"."id" <> 0)) LEFT JOIN "posts" AS "p" ON (("users"."id" = "p"."user_id") AND ((("p"."title" = 'a') OR ("p"."id" = 1)) OR (("p"."id" = 2) OR (NOT ("p"."id" = 3)))))"#
    )
  }

  @Test("FROM takes an alias")
  func testFromAlias() throws {
    let user = User.as("u")

    let query = Query {
      SELECT { user.name }
      FROM(user)
      WHERE { user.active }
    }

    #expect(
      try renderer.renderInline(query)
        == #"SELECT "u"."name" FROM "users" AS "u" WHERE "u"."active""#)
  }

  @Test("ORDER_BY sorts by each line in turn, after WHERE or straight after FROM or a JOIN")
  func testOrderBy() throws {
    let post = Post.as("p")

    #expect(
      try renderer.renderInline(
        Query {
          SELECT { User.id }
          FROM(User.self)
          JOIN(post) { User.id == post.userId }
          WHERE { User.active }
          ORDER_BY {
            User.name.lower().ascending()
            post.id.descending()
          }
        })
        == #"SELECT "users"."id" FROM "users" INNER JOIN "posts" AS "p" ON ("users"."id" = "p"."user_id") WHERE "users"."active" ORDER BY LOWER("users"."name") ASC, "p"."id" DESC"#
    )
    #expect(
      try renderer.renderInline(
        Query {
          SELECT(*)
          FROM(User.self)
          ORDER_BY { User.email.isNull.ascending() }
        }) == #"SELECT * FROM "users" ORDER BY ("users"."email" IS NULL) ASC"#)
  }

  @Test("ORDER_BY lines can use if, switch and for, and the clause is left out if all are skipped")
  func testConditionalOrderBy() throws {
    func query(byName: Bool?, newestFirst: Bool, columns: [Column<String>] = []) -> Query {
      Query {
        SELECT(*)
        FROM(User.self)
        ORDER_BY {
          if let byName {
            switch byName {
            case true: User.name.ascending()
            case false: User.email.ascending()
            }
          }
          for column in columns { column.descending() }
          if newestFirst { User.id.descending() }
        }
      }
    }

    #expect(
      try renderer.renderInline(query(byName: nil, newestFirst: false)) == #"SELECT * FROM "users""#
    )
    #expect(
      try renderer.renderInline(query(byName: true, newestFirst: true))
        == #"SELECT * FROM "users" ORDER BY "users"."name" ASC, "users"."id" DESC"#)
    #expect(
      try renderer.renderInline(query(byName: false, newestFirst: false, columns: [User.name]))
        == #"SELECT * FROM "users" ORDER BY "users"."email" ASC, "users"."name" DESC"#)
  }

  @Test("LIMIT comes after ORDER_BY, WHERE, a JOIN or FROM, with an optional offset")
  func testLimit() throws {
    #expect(
      try renderer.renderInline(
        Query {
          SELECT(*)
          FROM(User.self)
          WHERE { User.active }
          ORDER_BY { User.id.ascending() }
          LIMIT(20, offset: 40)
        })
        == #"SELECT * FROM "users" WHERE "users"."active" ORDER BY "users"."id" ASC LIMIT 20 OFFSET 40"#
    )
    #expect(
      try renderer.renderInline(
        Query {
          SELECT(*)
          FROM(User.self)
          WHERE { User.active }
          LIMIT(1)
        }) == #"SELECT * FROM "users" WHERE "users"."active" LIMIT 1"#)
    #expect(
      try renderer.renderInline(
        Query {
          SELECT(*)
          FROM(User.self)
          JOIN(Post.self) { User.id == Post.userId }
          LIMIT(0, offset: 0)
        })
        == #"SELECT * FROM "users" INNER JOIN "posts" ON ("users"."id" = "posts"."user_id") LIMIT 0 OFFSET 0"#
    )
  }

  @Test("A negative limit or offset throws, bound and inline")
  func testNegativeLimit() {
    func query(_ count: Int, offset: Int?) -> Query {
      Query {
        SELECT(*)
        FROM(User.self)
        LIMIT(count, offset: offset)
      }
    }

    let limit = SQLRenderError.negativeRowCount(clause: "LIMIT", count: -1)
    let offset = SQLRenderError.negativeRowCount(clause: "OFFSET", count: -20)
    #expect(throws: limit) { try renderer.render(query(-1, offset: nil)) }
    #expect(throws: limit) { try renderer.renderInline(query(-1, offset: 0)) }
    #expect(throws: offset) { try renderer.render(query(20, offset: -20)) }
    #expect(throws: offset) { try renderer.renderInline(query(20, offset: -20)) }
    #expect(offset.description == "OFFSET can't be negative: -20")
  }

  @Test("GROUP_BY and HAVING go between WHERE and ORDER_BY")
  func testGroupBy() throws {
    #expect(
      try renderer.renderInline(
        Query {
          SELECT {
            User.name.lower()
            COUNT(*)
          }
          FROM(User.self)
          WHERE { User.active }
          GROUP_BY {
            User.name.lower()
            User.active
          }
          HAVING {
            COUNT(*) > 1
            OR {
              User.id.max() < 100
              User.email.count() == 0
            }
          }
          ORDER_BY { COUNT(*).descending() }
          LIMIT(5)
        })
        == #"SELECT LOWER("users"."name"), COUNT(*) FROM "users" WHERE "users"."active" GROUP BY LOWER("users"."name"), "users"."active" HAVING ((COUNT(*) > 1) AND ((MAX("users"."id") < 100) OR (COUNT("users"."email") = 0))) ORDER BY COUNT(*) DESC LIMIT 5"#
    )
  }

  @Test("Each clause around GROUP_BY and HAVING is optional")
  func testGroupByOrder() throws {
    let prefix = #"SELECT COUNT(*) FROM "users" GROUP BY "users"."name""#
    let having = " HAVING (COUNT(*) > 1)"

    #expect(
      try renderer.renderInline(
        Query {
          SELECT { COUNT(*) }
          FROM(User.self)
          GROUP_BY { User.name }
        }) == prefix)
    #expect(
      try renderer.renderInline(
        Query {
          SELECT { COUNT(*) }
          FROM(User.self)
          GROUP_BY { User.name }
          ORDER_BY { User.name.ascending() }
        }) == prefix + #" ORDER BY "users"."name" ASC"#)
    #expect(
      try renderer.renderInline(
        Query {
          SELECT { COUNT(*) }
          FROM(User.self)
          GROUP_BY { User.name }
          LIMIT(1)
        }) == prefix + " LIMIT 1")
    #expect(
      try renderer.renderInline(
        Query {
          SELECT { COUNT(*) }
          FROM(User.self)
          GROUP_BY { User.name }
          HAVING { COUNT(*) > 1 }
        }) == prefix + having)
    #expect(
      try renderer.renderInline(
        Query {
          SELECT { COUNT(*) }
          FROM(User.self)
          GROUP_BY { User.name }
          HAVING { COUNT(*) > 1 }
          LIMIT(1)
        }) == prefix + having + " LIMIT 1")
  }

  @Test("A HAVING whose lines are all skipped is left out")
  func testSkippedHaving() throws {
    let minimum: Int? = nil
    #expect(
      try renderer.renderInline(
        Query {
          SELECT { COUNT(*) }
          FROM(User.self)
          GROUP_BY { User.name }
          HAVING { if let minimum { COUNT(*) >= minimum } }
        }) == #"SELECT COUNT(*) FROM "users" GROUP BY "users"."name""#)
  }

  @Test("SELECT_DISTINCT takes columns, expressions or a star, and the same clauses as SELECT")
  func testSelectDistinct() throws {
    #expect(
      try renderer.renderInline(
        Query {
          SELECT_DISTINCT {
            User.name.lower()
            Post.title
          }
          FROM(User.self)
          JOIN(Post.self) { User.id == Post.userId }
          WHERE { User.active }
          ORDER_BY { Post.title.ascending() }
          LIMIT(3)
        })
        == #"SELECT DISTINCT LOWER("users"."name"), "posts"."title" FROM "users" INNER JOIN "posts" ON ("users"."id" = "posts"."user_id") WHERE "users"."active" ORDER BY "posts"."title" ASC LIMIT 3"#
    )
    #expect(
      try renderer.renderInline(
        Query {
          SELECT_DISTINCT(*)
          FROM(User.self)
        }) == #"SELECT DISTINCT * FROM "users""#)
  }
}
