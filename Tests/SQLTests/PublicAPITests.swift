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
}
