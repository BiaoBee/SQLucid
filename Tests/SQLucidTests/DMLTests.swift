import Testing

@testable import SQLucid

@Schema(name: "notes")
private struct Note {
  @Column(.primaryKey) let id: Int
  @Column let body: String
}

/// Columns named like the write entry points, `User.insert`, `update` and `delete`.
@Schema(name: "odd")
private struct Odd {
  @Column(.primaryKey) let id: Int
  @Column let delete: Bool
  @Column let update: String?
}

@Suite("DML (SQLite)")
struct DMLTests {
  private let id = Column<Int>(name: "id")
  private let name = Column<String>(name: "name")
  private let age = Column<Int>(name: "age")
  private let notes = Column<String?>(name: "notes")
  private var users: TableSchema {
    TableSchema(name: "users", columns: [id, name, age, notes], primaryKey: ["id"])
  }

  @Test("Single-row INSERT renders its columns in the order they are set")
  func testSingleRowInsert() async throws {
    let statement = users.insert {
      name.set("Biao")
      id.set(1)
      age.set(18)
    }

    #expect(
      try SQLRenderer().renderInline(statement)
        == "INSERT INTO \"users\" (\"name\", \"id\", \"age\") VALUES ('Biao', 1, 18)"
    )
    #expect(
      SQLRenderer().renderInline(users.insertDefaultValues())
        == "INSERT INTO \"users\" DEFAULT VALUES")
  }

  @Test("A column left out by if, if let or switch is left out of the INSERT")
  func testInsertWithControlFlow() async throws {
    func insert(note: String?, adult: Bool) throws -> String {
      try SQLRenderer().renderInline(
        users.insert {
          id.set(1)
          if let note { notes.set(note) }
          if adult { age.set(18) } else { age.set(0) }
          switch note {
          case "named": name.set("Ada")
          default: name.set("Anonymous")
          }
        })
    }

    #expect(
      try insert(note: nil, adult: true)
        == "INSERT INTO \"users\" (\"id\", \"age\", \"name\") VALUES (1, 18, 'Anonymous')")
    #expect(
      try insert(note: "named", adult: false)
        == "INSERT INTO \"users\" (\"id\", \"notes\", \"age\", \"name\") VALUES (1, 'named', 0, 'Ada')"
    )
  }

  @Test("Multi-row INSERT renders one row per element, in the first row's column order")
  func testMultiRowInsertWithConflictMode() async throws {
    let people = [(1, "Biao", 18), (2, "Luo", 21)]

    let statement = users.insert(people, mode: .orIgnore) { person in
      if person.0 == 1 {
        id.set(person.0)
        name.set(person.1)
      } else {
        name.set(person.1)
        id.set(person.0)
      }
      age.set(person.2)
    }

    #expect(
      try SQLRenderer().renderInline(statement)
        == "INSERT OR IGNORE INTO \"users\" (\"id\", \"name\", \"age\") VALUES (1, 'Biao', 18), (2, 'Luo', 21)"
    )
  }

  @Test("Macro columns render unqualified in INSERT and SET")
  func testMacroColumnsInInsert() async throws {
    // swift-format-ignore
    let insert = Note.insert {
      .id(1)
      .body("x")
    }
    .onConflictUpdate(columns: .id) { _, excluded in .body(excluded.body) }

    #expect(
      try SQLRenderer().renderInline(insert)
        == "INSERT INTO \"notes\" (\"id\", \"body\") VALUES (1, 'x') ON CONFLICT (\"id\") DO UPDATE SET \"body\" = excluded.\"body\""
    )
    #expect(
      try SQLRenderer().renderInline(Note.update { .body("y") })
        == "UPDATE \"notes\" SET \"body\" = 'y'")
  }

  @Test("UPDATE with WHERE clause and expression assignment renders correctly")
  func testUpdateWithWhereClauseAndExpressionAssignment() async throws {
    let users = TableSchema(
      name: "users",
      columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "name"),
        Column<Int>(name: "age"),
        Column<Bool>(name: "active"),
      ],
      primaryKey: ["id"]
    )

    let name = Column<String>(name: "name")
    let age = Column<Int>(name: "age")
    let active = Column<Bool>(name: "active")

    let statement = users.update(where: age > 18) {
      name.set(name.lower())
      age.set(21)
      active.set(true)
    }

    #expect(
      try SQLRenderer().renderInline(statement)
        == "UPDATE \"users\" SET \"name\" = LOWER(\"name\"), \"age\" = 21, \"active\" = TRUE WHERE (\"age\" > 18)"
    )
  }

  @Test("UPDATE with conflict resolution renders correctly")
  func testUpdateWithConflictResolution() async throws {
    let users = TableSchema(
      name: "users",
      columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "name"),
      ],
      primaryKey: ["id"]
    )

    let statement = users.update(mode: .orIgnore) {
      Column<String>(name: "name").set("Biao")
    }

    #expect(
      try SQLRenderer().renderInline(statement)
        == "UPDATE OR IGNORE \"users\" SET \"name\" = 'Biao'"
    )
  }

  @Test("DELETE statements render correctly")
  func testDeleteStatements() async throws {
    let users = TableSchema(
      name: "users",
      columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "name"),
        Column<Int>(name: "age"),
      ],
      primaryKey: ["id"]
    )

    let statement = users.delete(where: Column<Int>(name: "age") < 18)

    #expect(
      try SQLRenderer().renderInline(statement)
        == "DELETE FROM \"users\" WHERE (\"age\" < 18)"
    )
  }

  @Test("UPSERT with DO NOTHING and DO UPDATE renders correctly")
  func testUpsertWithDoNothingAndDoUpdate() async throws {
    let users = TableSchema(
      name: "users",
      columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "name"),
        Column<Int>(name: "age"),
      ],
      primaryKey: ["id"]
    )

    let insert = users.insert {
      Column<Int>(name: "id").set(1)
      Column<String>(name: "name").set("Biao")
      Column<Int>(name: "age").set(18)
    }
    let doNothing = insert.onConflictDoNothing(columns: id)

    let doUpdate =
      insert
      .onConflictUpdate(columns: id) {
        Column<String>(name: "name").set(Column<String>(name: "name").excluded)
        Column<Int>(name: "age").set(Column<Int>(name: "age").excluded)
      }

    #expect(
      try SQLRenderer().renderInline(doNothing)
        == "INSERT INTO \"users\" (\"id\", \"name\", \"age\") VALUES (1, 'Biao', 18) ON CONFLICT (\"id\") DO NOTHING"
    )
    #expect(
      try SQLRenderer().renderInline(doUpdate)
        == "INSERT INTO \"users\" (\"id\", \"name\", \"age\") VALUES (1, 'Biao', 18) ON CONFLICT (\"id\") DO UPDATE SET \"name\" = excluded.\"name\", \"age\" = excluded.\"age\""
    )
  }

  @Test("NULL renders in inserts, updates, and upserts")
  func testNullRendering() async throws {
    let renderer = SQLRenderer()
    let missing: String? = nil

    #expect(
      try renderer.renderInline(
        users.insert {
          id.set(1)
          notes.set(nil)
        }) == "INSERT INTO \"users\" (\"id\", \"notes\") VALUES (1, NULL)"
    )
    #expect(
      try renderer.renderInline(
        users.insert {
          id.set(1)
          notes.set(missing)
        }) == "INSERT INTO \"users\" (\"id\", \"notes\") VALUES (1, NULL)"
    )
    #expect(
      try renderer.renderInline(users.update { notes.set(nil) })
        == "UPDATE \"users\" SET \"notes\" = NULL"
    )
    #expect(
      try renderer.renderInline(
        users.insert {
          id.set(1)
          notes.set("x")
        }
        .onConflictUpdate(columns: id) { notes.set(nil) }
      )
        == "INSERT INTO \"users\" (\"id\", \"notes\") VALUES (1, 'x') ON CONFLICT (\"id\") DO UPDATE SET \"notes\" = NULL"
    )
  }

  @Test("set on an optional column picks the value or NULL")
  func testSetWithOptional() async throws {
    let notes = Column<String?>(name: "notes")
    let present: String? = "hello"
    let missing: String? = nil

    #expect(notes.set(present) == notes.set("hello"))
    #expect(notes.set(present).value == .literal(.text("hello")))
    #expect(notes.set(missing).value == .literal(.null))
    #expect(notes.set(nil).value == .literal(.null))
  }

  @Test("Every write keeps its conflict mode, including through an upsert")
  func testModes() async throws {
    let renderer = SQLRenderer()

    #expect(
      try renderer.renderInline(users.insert(mode: .orReplace) { id.set(1) })
        == "INSERT OR REPLACE INTO \"users\" (\"id\") VALUES (1)")
    #expect(
      try renderer.renderInline(users.insert(mode: .orIgnore) { id.set(1) }.onConflictDoNothing())
        == "INSERT OR IGNORE INTO \"users\" (\"id\") VALUES (1) ON CONFLICT DO NOTHING")
    #expect(
      renderer.renderInline(users.insertDefaultValues(mode: .orIgnore))
        == "INSERT OR IGNORE INTO \"users\" DEFAULT VALUES")
    #expect(
      try renderer.renderInline(users.update(where: id == 1, mode: .orRollback) { age.set(2) })
        == "UPDATE OR ROLLBACK \"users\" SET \"age\" = 2 WHERE (\"id\" = 1)")
  }

  @Test("Conflict targets are typed columns, rendered unqualified")
  func testConflictTarget() async throws {
    // swift-format-ignore
    let insert = Note.insert {
      .id(1)
      .body("x")
    }

    #expect(
      try SQLRenderer().renderInline(insert.onConflictDoNothing(columns: .id, .body))
        == "INSERT INTO \"notes\" (\"id\", \"body\") VALUES (1, 'x') ON CONFLICT (\"id\", \"body\") DO NOTHING"
    )
  }

  @Test("A line inside if #available is kept")
  func testAvailability() async throws {
    let statement = users.insert {
      id.set(1)
      if #available(macOS 10.15, iOS 13, *) {
        name.set("new")
      }
    }

    #expect(
      try SQLRenderer().renderInline(statement)
        == "INSERT INTO \"users\" (\"id\", \"name\") VALUES (1, 'new')")
  }

  @Test("Infinity renders as a number SQLite reads as infinity")
  func testInfinity() async throws {
    let score = Column<Double>(name: "score")
    let table = TableSchema(name: "t", columns: [score])

    #expect(
      try SQLRenderer().renderInline(
        table.insert([Double.infinity, -.infinity]) { score.set($0) })
        == "INSERT INTO \"t\" (\"score\") VALUES (9e999), (-9e999)")
  }

  @Test("Columns named delete and update don't hide the write entry points")
  func testColumnsNamedLikeEntryPoints() async throws {
    let renderer = SQLRenderer()

    #expect(
      try renderer.renderInline(Odd.insert { .id(1).delete(true).update(nil) })
        == "INSERT INTO \"odd\" (\"id\", \"delete\", \"update\") VALUES (1, TRUE, NULL)")
    #expect(
      try renderer.renderInline(Odd.update(where: Odd.delete == true) { .update("x") })
        == "UPDATE \"odd\" SET \"update\" = 'x' WHERE (\"odd\".\"delete\" = TRUE)")
    #expect(
      try renderer.renderInline(Odd.delete(where: Odd.delete == true))
        == "DELETE FROM \"odd\" WHERE (\"odd\".\"delete\" = TRUE)")
  }
}
