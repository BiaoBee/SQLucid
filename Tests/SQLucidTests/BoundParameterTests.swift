//
//  BoundParameterTests.swift
//  SQLucid
//

import Foundation
import SQLucid
import Testing

// `render` writes a `?` for each value and returns the values in placeholder order, through the
// public API only: no `@testable`. `renderInline` is checked against the same statements.

@Schema(name: "events")
private struct Event {
  @Column(.primaryKey) let id: Int
  @Column let title: String
  @Column let note: String?
  @Column let score: Double
  @Column let at: Date
  @Column let payload: Data
  @Column let done: Bool
}

@Schema(name: "tickets")
private struct Ticket {
  @Column(.primaryKey) let id: Int
  @Column(name: "event_id") let eventId: Int
  @Column let seat: String
}

@Suite("Bound parameters")
struct BoundParameterTests {
  private let renderer = SQLRenderer()

  @Test("An update binds its values, then its condition, in order")
  func testUpdateOrder() throws {
    // swift-format-ignore
    let statement = try renderer.render(
      Event.update(where: Event.id == 7 && Event.title != "x") {
        .title("O'Brien")
        .note(nil)
      })
    #expect(
      statement.sql
        == #"UPDATE "events" SET "title" = ?, "note" = ? WHERE (("events"."id" = ?) AND ("events"."title" <> ?))"#
    )
    #expect(statement.arguments == [.text("O'Brien"), .null, .integer(7), .text("x")])
  }

  @Test("A multi-row insert binds row by row in column order, then the upsert's values")
  func testInsertAndUpsertOrder() throws {
    // swift-format-ignore
    let statement = try renderer.render(
      Ticket.insert([(1, "A1"), (2, "B2")]) { row in
        .seat(row.1)
        .id(row.0)
        .eventId(9)
      }
      .onConflictUpdate(columns: .id) { _, excluded in
        .seat(excluded.seat.coalesce(with: "none"))
      })
    #expect(
      statement.sql
        == #"INSERT INTO "tickets" ("seat", "id", "event_id") VALUES (?, ?, ?), (?, ?, ?) ON CONFLICT ("id") DO UPDATE SET "seat" = COALESCE(excluded."seat", ?)"#
    )
    #expect(
      statement.arguments == [
        .text("A1"), .integer(1), .integer(9), .text("B2"), .integer(2), .integer(9), .text("none"),
      ])
  }

  @Test("A query binds its selected values, join, WHERE, GROUP BY, HAVING, ORDER BY, then LIMIT")
  func testQueryOrder() throws {
    let ticket = Ticket.as("t")
    let statement = try renderer.render(
      Query {
        SELECT {
          Event.title.coalesce(with: "untitled")
        }
        FROM(Event.self)
        JOIN(ticket) { Event.id == ticket.eventId && ticket.seat != "X0" }
        WHERE {
          Event.id.isIn([3, 1, 2])
          Event.score.between(1.5, 2.5)
          Event.title.like("a%")
        }
        GROUP_BY { Event.title.coalesce(with: "group") }
        HAVING { COUNT(*) > 4 }
        ORDER_BY {
          Event.note.coalesce(with: "zz").descending()
          Event.id.ascending()
        }
        LIMIT(20, offset: 0)
      })
    #expect(
      statement.arguments == [
        .text("untitled"), .text("X0"), .integer(3), .integer(1), .integer(2), .real(1.5),
        .real(2.5), .text("a%"), .text("group"), .integer(4), .text("zz"),
        .integer(20), .integer(0),
      ])
    #expect(statement.sql.hasSuffix(" LIMIT ? OFFSET ?"))
    #expect(!statement.sql.contains("'"))
    #expect(statement.sql.filter { $0 == "?" }.count == statement.arguments.count)
  }

  @Test("NULL stays syntax in IS NULL, and is bound as a value")
  func testNull() throws {
    let delete = try renderer.render(Event.delete(where: Event.note == nil))
    #expect(delete.sql == #"DELETE FROM "events" WHERE ("events"."note" IS NULL)"#)
    #expect(delete.arguments.isEmpty)
  }

  @Test("Bool binds as 0 or 1 and Date as the text an inline literal writes")
  func testValueConversion() throws {
    let date = Date(timeIntervalSince1970: 1_000_000_000.25)
    // swift-format-ignore
    let update = Event.update(where: Event.at < date) {
      .done(true)
      .score(.infinity)
      .payload(Data([0, 255]))
    }
    let statement = try renderer.render(update)
    #expect(
      statement.arguments == [
        .integer(1), .real(.infinity), .blob(Data([0, 255])), .text("2001-09-09T01:46:40.250Z"),
      ])
    #expect(
      try renderer.renderInline(update)
        == #"UPDATE "events" SET "done" = TRUE, "score" = 9e999, "payload" = X'00FF' WHERE ("events"."at" < '2001-09-09T01:46:40.250Z')"#
    )
  }

  @Test("NaN still throws, as SQLite binds it as NULL")
  func testNaN() {
    #expect(throws: SQLRenderError.notANumber) {
      try renderer.render(Event.update { .score(.nan) })
    }
  }

  @Test("render throws past the placeholder limit; renderInline has none")
  func testParameterLimit() throws {
    // swift-format-ignore
    let insert = Ticket.insert(Array(1...4)) { id in
      .id(id)
      .eventId(1)
    }
    #expect(try SQLRenderer(maximumParameterCount: 8).render(insert).arguments.count == 8)
    let error = #expect(throws: SQLRenderError.tooManyParameters(count: 8, limit: 7)) {
      try SQLRenderer(maximumParameterCount: 7).render(insert)
    }
    #expect(error?.description.contains("8 values, more than the limit of 7") == true)
    #expect(try SQLRenderer(maximumParameterCount: 7).renderInline(insert).contains("(4, 1)"))
  }

  @Test("A statement with no values has no arguments, and DMLStatement binds as its statement does")
  func testNoArguments() throws {
    #expect(
      renderer.render(Event.insertDefaultValues())
        == SQLStatement(sql: #"INSERT INTO "events" DEFAULT VALUES"#))
    #expect(
      try renderer.render(DMLStatement.insert(Ticket.insert { .id(1).eventId(2).seat("A") }))
        .arguments == [.integer(1), .integer(2), .text("A")])
  }
}
