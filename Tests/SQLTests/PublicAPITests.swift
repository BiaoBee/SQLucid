//
//  PublicAPITests.swift
//  SQL
//

import Foundation
import SQL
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
  func testPublicExpressions() {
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
      SQLRenderer().render(query)
        == "SELECT \"accounts\".\"id\", COUNT(*) FROM \"accounts\" WHERE ((UPPER(\"accounts\".\"name\") = 'A') AND \"accounts\".\"active\")"
    )
  }

  @Test("Expressions can be rendered on their own")
  func testRenderingAnExpression() {
    #expect(SQLRenderer().render(PublicAPIAccount.name.lower()) == "LOWER(\"accounts\".\"name\")")
  }

  @Test("Writes are set lines, for one row, many rows, updates, upserts and deletes")
  func testPublicWrites() {
    let nickname: String? = nil
    let single = PublicAPIAccount.schema.insert {
      PublicAPIAccount.id.set(1)
      if let nickname {
        PublicAPIAccount.name.set(nickname)
      } else {
        PublicAPIAccount.name.set("Ada")
      }
    }
    let many = PublicAPIAccount.schema.insert([(2, "Bob"), (3, "Cy")]) { account in
      PublicAPIAccount.id.set(account.0)
      PublicAPIAccount.name.set(account.1)
      PublicAPIAccount.active.set(true)
    }
    .onConflictUpdate(columns: [PublicAPIAccount.id]) {
      PublicAPIAccount.name.set(PublicAPIAccount.name.excluded)
    }
    let update = PublicAPIAccount.schema.update(where: PublicAPIAccount.id == 1) {
      PublicAPIAccount.name.set(PublicAPIAccount.name.upper())
      PublicAPIAccount.active.set(PublicAPIAccount.id > 1)
    }
    let renderer = SQLRenderer()

    #expect(
      renderer.render(single) == "INSERT INTO \"accounts\" (\"id\", \"name\") VALUES (1, 'Ada')")
    #expect(
      renderer.render(many)
        == "INSERT INTO \"accounts\" (\"id\", \"name\", \"active\") VALUES (2, 'Bob', TRUE), (3, 'Cy', TRUE) ON CONFLICT (\"id\") DO UPDATE SET \"name\" = excluded.\"name\""
    )
    #expect(
      renderer.render(update)
        == "UPDATE \"accounts\" SET \"name\" = UPPER(\"accounts\".\"name\"), \"active\" = (\"accounts\".\"id\" > 1) WHERE (\"accounts\".\"id\" = 1)"
    )
    #expect(
      renderer.render(
        .delete(PublicAPIAccount.schema.delete(where: PublicAPIAccount.active == false)))
        == "DELETE FROM \"accounts\" WHERE (\"accounts\".\"active\" = FALSE)")
  }
}
