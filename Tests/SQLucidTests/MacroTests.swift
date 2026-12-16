//
//  MacroTests.swift
//  SQLucidTests
//
//  Created by Biao Luo on 23/04/2026.
//

import Testing

@testable import SQLucid

@Suite("Macros")
struct MacroTests {
  @Schema(name: "users", ifNotExists: true)
  struct User {
    @Column(.primaryKey) let id: Int
    @Column(.unique) let email: String
    @Column(default: "Anonymous") let name: String
    @Column let age: Int?
    @Column(default: true) let active: Bool
    @Column let notes: String?
    let ignored: String
  }

  @Schema
  struct Book {
    @Column let id: Int
    @Column let name: String
    @Column(name: "isbn_code") let isbn: String
    let ignored: Bool
  }

  @SQLucid.Schema(name: "qualified")
  struct Qualified {
    @SQLucid.Column(.primaryKey) let id: Int
  }

  @Test("Module-qualified attributes are recognized")
  func testModuleQualifiedAttributes() async throws {
    #expect(Qualified.schema.columns.count == 1)
    #expect(Qualified.schema.primaryKey == ["id"])
  }

  @Test("Schema and columns are generated from model properties")
  func testGeneratedSchemaAndColumns() async throws {
    #expect(User.schema.name == "users")
    #expect(User.schema.primaryKey == ["id"])
    #expect(User.schema.ifNotExists)
    #expect(User.schema.columns.count == 6)

    #expect(User.id.name == "id")
    #expect(User.id.sqlType == .integer)
    #expect(User.email.sqlType == .text)
    #expect(User.name.sqlType == .text)
    #expect(User.age.sqlType == .integer)
    #expect(User.notes.sqlType == .text)

    let rendered = try SQLRenderer().renderCreateTable(User.schema)
    #expect(
      rendered
        == "CREATE TABLE IF NOT EXISTS \"users\" (\"id\" INTEGER NOT NULL, \"email\" TEXT NOT NULL UNIQUE, \"name\" TEXT NOT NULL DEFAULT 'Anonymous', \"age\" INTEGER, \"active\" INTEGER NOT NULL DEFAULT TRUE, \"notes\" TEXT, PRIMARY KEY (\"id\"))"
    )

    let bookRendered = try SQLRenderer().renderCreateTable(Book.schema)
    #expect(
      bookRendered
        == "CREATE TABLE \"book\" (\"id\" INTEGER NOT NULL, \"name\" TEXT NOT NULL, \"isbn_code\" TEXT NOT NULL)"
    )
  }

  @Test("Generated columns work in queries")
  func testGeneratedColumnsInQueries() async throws {
    let query = User.schema
      .select([User.id, User.email, User.name])
      .where((User.email.like("%@example.com")) && (User.age.isNull))

    let rendered = try SQLRenderer().renderInline(query)

    #expect(
      rendered
        == "SELECT \"users\".\"id\", \"users\".\"email\", \"users\".\"name\" FROM \"users\" WHERE ((\"users\".\"email\" LIKE '%@example.com') AND (\"users\".\"age\" IS NULL))"
    )
  }
}
