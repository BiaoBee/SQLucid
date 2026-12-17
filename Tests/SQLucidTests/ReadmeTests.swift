//
//  ReadmeTests.swift
//  SQLucid
//

import Foundation
import SQLucid
import Testing

// The examples in README.md and Docs/, with the models they declare, rendering the SQL they show.
// Like the public API tests, this file has no `@testable`. If a test here changes, update the
// document it comes from too.

@Suite("README examples")
struct ReadmeTests {
  @Schema(name: "users", ifNotExists: true)
  struct User {
    @Column(.primaryKey) let id: Int
    @Column(.unique) let email: String
    @Column(default: "Anonymous") let name: String
    @Column let age: Int?
    @Column(default: true) let active: Bool
    @Column let notes: String?

    let transientLabel: String
  }

  @Schema(name: "posts")
  struct Post {
    @Column(.primaryKey) let id: Int
    @Column(name: "user_id") let userId: Int
    @Column let title: String
  }

  @Schema(name: "employees")
  struct Employee {
    @Column(.primaryKey) let id: Int
    @Column let name: String
    @Column(name: "manager_id") let managerId: Int?
  }

  private let renderer = SQLRenderer()

  /// The quick start's model, named apart from the other examples' `User`.
  @Schema(name: "users")
  struct QuickStartUser {
    @Column(.primaryKey) let id: Int
    @Column(.unique) let email: String
    @Column let name: String?
  }

  @Test("Quick start")
  func testQuickStart() throws {
    #expect(
      try renderer.renderCreateTable(QuickStartUser.schema)
        == #"CREATE TABLE "users" ("id" INTEGER NOT NULL, "email" TEXT NOT NULL UNIQUE, "name" TEXT, PRIMARY KEY ("id"))"#
    )

    let insert = try renderer.render(
      QuickStartUser.insert { .id(1).email("ada@example.com").name("Ada") })
    #expect(insert.sql == #"INSERT INTO "users" ("id", "email", "name") VALUES (?, ?, ?)"#)
    #expect(insert.arguments == [.integer(1), .text("ada@example.com"), .text("Ada")])

    let query = try renderer.render(
      Query {
        SELECT { QuickStartUser.name }
        FROM(QuickStartUser.self)
        WHERE { QuickStartUser.email == "ada@example.com" }
      })
    #expect(query.sql == #"SELECT "users"."name" FROM "users" WHERE ("users"."email" = ?)"#)
    #expect(query.arguments == [.text("ada@example.com")])
  }

  @Test("Building Queries")
  func testQuery() throws {
    let query = Query {
      SELECT {
        User.id
        User.name
      }
      FROM(User.self)
      WHERE {
        User.active == true
        User.name.like("%Swift%")
      }
    }

    let statement = try renderer.render(query)
    #expect(
      statement.sql
        == #"SELECT "users"."id", "users"."name" FROM "users" WHERE (("users"."active" = ?) AND ("users"."name" LIKE ?))"#
    )
    #expect(statement.arguments == [.integer(1), .text("%Swift%")])
    #expect(
      try renderer.renderInline(query)
        == #"SELECT "users"."id", "users"."name" FROM "users" WHERE (("users"."active" = TRUE) AND ("users"."name" LIKE '%Swift%'))"#
    )
  }

  @Test("Conditions: OR inside WHERE")
  func testOr() throws {
    let query = Query {
      SELECT(*)
      FROM(User.self)
      WHERE {
        User.active == true
        OR {
          User.notes == nil
          User.email.like("%@example.com")
        }
      }
    }

    #expect(
      try renderer.renderInline(query).hasSuffix(
        #"WHERE (("users"."active" = TRUE) AND (("users"."notes" IS NULL) OR ("users"."email" LIKE '%@example.com')))"#
      )
    )
  }

  @Schema(name: "comments")
  struct Comment {
    @Column(.primaryKey) let id: Int
    @Column(name: "user_id", references: User.self, onDelete: .cascade) let userId: Int
    @Column(name: "reply_to", references: Comment.self, onDelete: .setNull) let replyTo: Int?
    @Column(name: "author_email", references: User.self, column: "email") let authorEmail: String
  }

  @Test("Foreign keys")
  func testForeignKeys() throws {
    #expect(
      try renderer.renderCreateTable(Comment.schema)
        == #"CREATE TABLE "comments" ("id" INTEGER NOT NULL, "user_id" INTEGER NOT NULL REFERENCES "users" ("id") ON DELETE CASCADE, "reply_to" INTEGER REFERENCES "comments" ("id") ON DELETE SET NULL, "author_email" TEXT NOT NULL REFERENCES "users" ("email"), PRIMARY KEY ("id"))"#
    )
  }

  @Test("Arithmetic")
  func testArithmetic() throws {
    #expect(
      try renderer.renderInline(User.update(where: User.id == 1) { old in .age(old.age + 1) })
        == #"UPDATE "users" SET "age" = ("users"."age" + 1) WHERE ("users"."id" = 1)"#)
    #expect(
      try renderer.renderInline(User.age.asDouble() / 2)
        == #"(CAST("users"."age" AS REAL) / 2.0)"#)
  }

  @Test("Distinct rows")
  func testSelectDistinct() throws {
    let query = Query {
      SELECT_DISTINCT { User.name }
      FROM(User.self)
    }

    #expect(try renderer.renderInline(query) == #"SELECT DISTINCT "users"."name" FROM "users""#)
  }

  @Test("Grouping")
  func testGroupBy() throws {
    let query = Query {
      SELECT {
        User.name
        Post.id.count()
      }
      FROM(User.self)
      LEFT_JOIN(Post.self) { User.id == Post.userId }
      WHERE { User.active == true }
      GROUP_BY {
        User.id
        User.name
      }
      HAVING { Post.id.count() < 10 }
      ORDER_BY { Post.id.count().descending() }
    }

    #expect(
      try renderer.renderInline(query)
        == #"SELECT "users"."name", COUNT("posts"."id") FROM "users" LEFT JOIN "posts" ON ("users"."id" = "posts"."user_id") WHERE ("users"."active" = TRUE) GROUP BY "users"."id", "users"."name" HAVING (COUNT("posts"."id") < 10) ORDER BY COUNT("posts"."id") DESC"#
    )
  }

  @Test("Sorting")
  func testOrderBy() throws {
    func users(newestFirst: Bool) -> Query {
      Query {
        SELECT(*)
        FROM(User.self)
        WHERE { User.active == true }
        ORDER_BY {
          if newestFirst { User.id.descending() }
          User.name.lower().ascending()
        }
      }
    }

    #expect(
      try renderer.renderInline(users(newestFirst: true))
        == #"SELECT * FROM "users" WHERE ("users"."active" = TRUE) ORDER BY "users"."id" DESC, LOWER("users"."name") ASC"#
    )

    let nullsLast = Query {
      SELECT(*)
      FROM(User.self)
      ORDER_BY {
        User.age.isNull.ascending()
        User.age.ascending()
      }
    }
    #expect(
      try renderer.renderInline(nullsLast).hasSuffix(
        #"ORDER BY ("users"."age" IS NULL) ASC, "users"."age" ASC"#))
  }

  @Test("Limiting")
  func testLimit() throws {
    func users(page: Int) -> Query {
      Query {
        SELECT(*)
        FROM(User.self)
        ORDER_BY { User.id.ascending() }
        LIMIT(20, offset: page * 20)
      }
    }

    let statement = try renderer.render(users(page: 2))
    #expect(
      statement.sql == #"SELECT * FROM "users" ORDER BY "users"."id" ASC LIMIT ? OFFSET ?"#)
    #expect(statement.arguments == [.integer(20), .integer(40)])
  }

  @Test("Joins and aliases: a join")
  func testJoin() throws {
    let query = Query {
      SELECT {
        User.name
        Post.title
      }
      FROM(User.self)
      JOIN(Post.self) { User.id == Post.userId }
      WHERE { Post.title.like("%Swift%") }
    }

    #expect(
      try renderer.renderInline(query)
        == #"SELECT "users"."name", "posts"."title" FROM "users" INNER JOIN "posts" ON ("users"."id" = "posts"."user_id") WHERE ("posts"."title" LIKE '%Swift%')"#
    )
  }

  @Test("Joins and aliases: a self-join")
  func testSelfJoin() throws {
    let manager = Employee.as("m")

    let query = Query {
      SELECT {
        Employee.name
        manager.name
      }
      FROM(Employee.self)
      LEFT_JOIN(manager) { Employee.managerId == manager.id }
    }

    #expect(
      try renderer.renderInline(query)
        == #"SELECT "employees"."name", "m"."name" FROM "employees" LEFT JOIN "employees" AS "m" ON ("employees"."manager_id" = "m"."id")"#
    )
  }

  @Test("Rendering: a column or expression on its own")
  func testExpression() throws {
    #expect(try renderer.renderInline(User.name.upper()) == #"UPPER("users"."name")"#)
  }
}
