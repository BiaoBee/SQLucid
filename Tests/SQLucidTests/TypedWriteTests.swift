//
//  TypedWriteTests.swift
//  SQLucid
//

import Foundation
import SQLucid
import Testing

// Writes through the public, typed entry points only: no `@testable`. The control flow of the
// leading-dot blocks, every conflict mode, and statements rendered through `DMLStatement`.

@Schema(name: "items")
private struct Item {
  @Column(.primaryKey) let id: Int
  @Column let name: String
  @Column let note: String?
  @Column let flag: Bool
}

private enum Kind {
  case plain
  case flagged
  case noted(String)
}

@Suite("Typed writes")
struct TypedWriteTests {
  private let renderer = SQLRenderer()

  private func insert(note: String?, flagged: Bool, kind: Kind) -> InsertStatement<Item> {
    Item.insert {
      .id(1)
      if let note {
        .note(note)
      }
      if flagged {
        .flag(true)
      } else {
        .flag(false)
      }
      switch kind {
      case .plain:
        .name("plain")
      case .flagged:
        .name("flagged")
      case .noted(let text):
        .name(text)
      }
    }
  }

  @Test("if, if/else and switch keep the lines of the branch taken")
  func testControlFlow() throws {
    #expect(
      try renderer.renderInline(insert(note: "n", flagged: true, kind: .plain))
        == #"INSERT INTO "items" ("id", "note", "flag", "name") VALUES (1, 'n', TRUE, 'plain')"#)
    #expect(
      try renderer.renderInline(insert(note: nil, flagged: false, kind: .flagged))
        == #"INSERT INTO "items" ("id", "flag", "name") VALUES (1, FALSE, 'flagged')"#)
    #expect(
      try renderer.renderInline(insert(note: nil, flagged: true, kind: .noted("x")))
        == #"INSERT INTO "items" ("id", "flag", "name") VALUES (1, TRUE, 'x')"#)
  }

  @Test("A line inside if #available is kept")
  func testAvailability() throws {
    let statement = Item.update(where: Item.id == 1) {
      .flag(true)
      if #available(macOS 10.15, iOS 13, *) {
        .name("new")
      }
    }

    #expect(
      try renderer.renderInline(statement)
        == #"UPDATE "items" SET "flag" = TRUE, "name" = 'new' WHERE ("items"."id" = 1)"#)
  }

  @Test("old is the row before the update, rendered as the table's columns")
  func testOldRow() throws {
    // swift-format-ignore
    #expect(
      try renderer.renderInline(
        Item.update(where: Item.id == 1) { old in
          .name(old.name.upper())
          .note(old.note.coalesce(with: old.name))
        })
        == #"UPDATE "items" SET "name" = UPPER("items"."name"), "note" = COALESCE("items"."note", "items"."name") WHERE ("items"."id" = 1)"#
    )
    #expect(
      try renderer.renderInline(Item.update(mode: .orIgnore) { .flag($0.flag == false) })
        == #"UPDATE OR IGNORE "items" SET "flag" = ("items"."flag" = FALSE)"#)
    #expect(
      try renderer.renderInline(Item.update { old in .name(old.name.lower()) })
        == renderer.renderInline(Item.update { .name(Item.name.lower()) }))
  }

  @Test("An upsert reads old as the table's columns and excluded as SQLite's excluded row")
  func testUpsertRows() throws {
    // swift-format-ignore
    #expect(
      try renderer.renderInline(
        Item.insert { .id(1).name("a") }
          .onConflictUpdate(columns: .id) { old, excluded in
            .name(excluded.name.upper())
            .note(old.note.coalesce(with: excluded.name))
          })
        == #"INSERT INTO "items" ("id", "name") VALUES (1, 'a') ON CONFLICT ("id") DO UPDATE SET "name" = UPPER(excluded."name"), "note" = COALESCE("items"."note", excluded."name")"#
    )
    #expect(
      try renderer.renderInline(
        Item.insert { .id(1) }.onConflictUpdate { _, excluded in .flag(excluded.flag) })
        == #"INSERT INTO "items" ("id") VALUES (1) ON CONFLICT DO UPDATE SET "flag" = excluded."flag""#
    )
  }

  @Test("A block whose lines are all skipped throws when rendered, so the caller can handle it")
  func testAllSkippedThrows() throws {
    func update(name: String?, note: String?) -> UpdateStatement {
      Item.update(where: Item.id == 1) {
        if let name { .name(name) }
        if let note { .note(note) }
      }
    }

    #expect(
      try renderer.renderInline(update(name: "a", note: nil))
        == #"UPDATE "items" SET "name" = 'a' WHERE ("items"."id" = 1)"#)
    #expect(throws: SQLRenderError.noColumnSet(clause: "UPDATE")) {
      try renderer.renderInline(update(name: nil, note: nil))
    }

    let names: [String?] = ["a", nil]
    // swift-format-ignore
    let insert = Item.insert(names) { name in
      .id(1)
      if let name { .name(name) }
    }
    #expect(
      throws: SQLRenderError.rowsSetDifferentColumns(
        row: 2, columns: ["id"], firstRow: ["id", "name"])
    ) {
      try renderer.renderInline(insert)
    }
    #expect(throws: SQLRenderError.noRows) {
      try renderer.renderInline(Item.insert([String]()) { .name($0) })
    }
  }

  @Test("Every typed write keeps its conflict mode")
  func testModes() throws {
    #expect(
      try renderer.renderInline(Item.insert(mode: .orReplace) { .id(1) })
        == #"INSERT OR REPLACE INTO "items" ("id") VALUES (1)"#)
    #expect(
      try renderer.renderInline(Item.insert([1, 2], mode: .orIgnore) { .id($0) })
        == #"INSERT OR IGNORE INTO "items" ("id") VALUES (1), (2)"#)
    #expect(
      renderer.renderInline(Item.insertDefaultValues(mode: .orIgnore))
        == #"INSERT OR IGNORE INTO "items" DEFAULT VALUES"#)
    #expect(
      try renderer.renderInline(Item.update(mode: .orFail) { .flag(true) })
        == #"UPDATE OR FAIL "items" SET "flag" = TRUE"#)
    #expect(
      try renderer.renderInline(Item.update(where: Item.id == 1, mode: .orRollback) { .flag(true) })
        == #"UPDATE OR ROLLBACK "items" SET "flag" = TRUE WHERE ("items"."id" = 1)"#)
  }

  @Test("A statement renders the same through DMLStatement")
  func testThroughDMLStatement() throws {
    let upsert = Item.insert(mode: .orIgnore) { .id(1).name("a") }
      .onConflictUpdate(columns: .id) { _, excluded in .name(excluded.name) }
    let skip = Item.insert { .id(1) }.onConflictDoNothing(columns: .id)
    let defaults = Item.insertDefaultValues(mode: .orReplace)
    let update = Item.update(where: Item.id == 1, mode: .orAbort) { .flag(false) }
    let delete = Item.delete(where: Item.id == 1)

    #expect(
      try renderer.renderInline(.insert(upsert))
        == #"INSERT OR IGNORE INTO "items" ("id", "name") VALUES (1, 'a') ON CONFLICT ("id") DO UPDATE SET "name" = excluded."name""#
    )
    #expect(try renderer.renderInline(.insert(upsert)) == renderer.renderInline(upsert))
    #expect(try renderer.renderInline(.insert(skip)) == renderer.renderInline(skip))
    #expect(
      try renderer.renderInline(.insert(defaults))
        == #"INSERT OR REPLACE INTO "items" DEFAULT VALUES"#)
    #expect(try renderer.renderInline(.update(update)) == renderer.renderInline(update))
    #expect(try renderer.renderInline(.delete(delete)) == renderer.renderInline(delete))
  }
}
