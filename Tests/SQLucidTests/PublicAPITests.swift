//
//  PublicAPITests.swift
//  SQLucid
//

import Foundation
import SQLucid
import Testing

// This file deliberately has no `@testable`, so it sees only what users of the library see.

@Schema(name: "accounts")
struct PublicAPIAccount {
  @Column(.primaryKey) let id: Int
  @Column let name: String
  @Column let active: Bool
}

// `Expression` must mean Foundation's type here. It would be ambiguous if the library made its
// own `Expression` public, and then this file wouldn't compile.
@available(macOS 15, iOS 18, tvOS 18, watchOS 11, *)
typealias FoundationExpression = Expression<Int, Int>

@Suite("Public API")
struct PublicAPITests {
  @Test("Queries can be written with public names, alongside Foundation")
  func testPublicExpressions() throws {
    let condition: SQLExpression<Bool> =
      (PublicAPIAccount.name.upper() == "A") && PublicAPIAccount.active
    let query = Query {
      SELECT {
        PublicAPIAccount.id
        COUNT(*)
      }
      FROM(PublicAPIAccount.self)
      WHERE { condition }
    }

    #expect(
      try SQLRenderer().renderInline(query)
        == "SELECT \"accounts\".\"id\", COUNT(*) FROM \"accounts\" WHERE ((UPPER(\"accounts\".\"name\") = 'A') AND \"accounts\".\"active\")"
    )
  }

  @Test("Expressions can be rendered on their own")
  func testRenderingAnExpression() throws {
    #expect(
      try SQLRenderer().renderInline(PublicAPIAccount.name.lower())
        == "LOWER(\"accounts\".\"name\")")
  }

  @Test("Indexes and conflict targets name the table's columns with a leading dot")
  func testLeadingDotColumns() throws {
    let renderer = SQLRenderer()

    #expect(
      try renderer.render(
        .createIndex(
          PublicAPIAccount.index(
            name: "accounts_name", columns: .name, isUnique: true, ifNotExists: true)))
        == "CREATE UNIQUE INDEX IF NOT EXISTS \"accounts_name\" ON \"accounts\" (\"name\")")
    #expect(
      try renderer.render(.createIndex(PublicAPIAccount.index(name: "a", columns: .name, .active)))
        == "CREATE INDEX \"a\" ON \"accounts\" (\"name\", \"active\")")
    #expect(
      try renderer.renderInline(
        PublicAPIAccount.insert { .id(1) }.onConflictDoNothing(columns: .id, .name))
        == "INSERT INTO \"accounts\" (\"id\") VALUES (1) ON CONFLICT (\"id\", \"name\") DO NOTHING")
    #expect(
      try renderer.renderInline(PublicAPIAccount.insert { .id(1) }.onConflictUpdate { .name("x") })
        == "INSERT INTO \"accounts\" (\"id\") VALUES (1) ON CONFLICT DO UPDATE SET \"name\" = 'x'")
  }

  @Test("Writes are .column(…) lines, for one row, many rows, updates, upserts and deletes")
  func testPublicWrites() throws {
    let nickname: String? = nil
    let single = PublicAPIAccount.insert {
      .id(1)
      if let nickname {
        .name(nickname)
      } else {
        .name("Ada")
      }
    }
    // swift-format-ignore
    let many = PublicAPIAccount.insert([(2, "Bob"), (3, "Cy")]) { account in
      .id(account.0)
      .name(account.1)
      .active(true)
    }
    .onConflictUpdate(columns: .id) { _, excluded in
      .name(excluded.name)
    }
    // swift-format-ignore
    let update = PublicAPIAccount.update(where: PublicAPIAccount.id == 1) {
      .name(PublicAPIAccount.name.upper())
      .active(PublicAPIAccount.id > 1)
    }
    let renderer = SQLRenderer()

    #expect(
      try renderer.renderInline(single)
        == "INSERT INTO \"accounts\" (\"id\", \"name\") VALUES (1, 'Ada')"
    )
    #expect(
      try renderer.renderInline(many)
        == "INSERT INTO \"accounts\" (\"id\", \"name\", \"active\") VALUES (2, 'Bob', TRUE), (3, 'Cy', TRUE) ON CONFLICT (\"id\") DO UPDATE SET \"name\" = excluded.\"name\""
    )
    #expect(
      try renderer.renderInline(update)
        == "UPDATE \"accounts\" SET \"name\" = UPPER(\"accounts\".\"name\"), \"active\" = (\"accounts\".\"id\" > 1) WHERE (\"accounts\".\"id\" = 1)"
    )
    #expect(
      try renderer.renderInline(
        .delete(PublicAPIAccount.delete(where: PublicAPIAccount.active == false)))
        == "DELETE FROM \"accounts\" WHERE (\"accounts\".\"active\" = FALSE)")
  }
}
