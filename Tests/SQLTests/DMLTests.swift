import Testing

@testable import SQL

@Suite("DML (SQLite)")
struct DMLTests {
  @Test("Single-row INSERT renders correctly")
  func testSingleRowInsert() async throws {
    let users = TableSchema(
      name: "users",
      columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "name"),
        Column<Int>(name: "age"),
      ],
      primaryKey: ["id"]
    )

    let statement = users.insert(
      columns: ["id", "name", "age"],
      rows: [[.integer(1), .text("Biao"), .integer(18)]]
    )

    #expect(
      SQLRenderer().render(statement)
        == "INSERT INTO \"users\" (\"id\", \"name\", \"age\") VALUES (1, 'Biao', 18)"
    )
  }

  @Test("Inferred-column INSERT and DEFAULT VALUES render correctly")
  func testInferredInsertAndDefaultValues() async throws {
    let users = TableSchema(
      name: "users",
      columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "name"),
        Column<Int>(name: "age"),
      ],
      primaryKey: ["id"]
    )

    let inferred = users.insert([
      .integer(1),
      .text("Biao"),
      .integer(18),
    ])
    let defaults = users.insertDefaultValues()

    #expect(
      SQLRenderer().render(inferred)
        == "INSERT INTO \"users\" (\"id\", \"name\", \"age\") VALUES (1, 'Biao', 18)"
    )
    #expect(
      SQLRenderer().render(defaults)
        == "INSERT INTO \"users\" DEFAULT VALUES"
    )
  }

  @Test("Multi-row INSERT with conflict mode renders correctly")
  func testMultiRowInsertWithConflictMode() async throws {
    let users = TableSchema(
      name: "users",
      columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "name"),
        Column<Int>(name: "age"),
      ],
      primaryKey: ["id"]
    )

    let statement = users.insert(
      columns: ["id", "name", "age"],
      rows: [
        [.integer(1), .text("Biao"), .integer(18)],
        [.integer(2), .text("Luo"), .integer(21)],
      ],
      mode: .orIgnore
    )

    #expect(
      SQLRenderer().render(statement)
        == "INSERT OR IGNORE INTO \"users\" (\"id\", \"name\", \"age\") VALUES (1, 'Biao', 18), (2, 'Luo', 21)"
    )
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

    let statement = users.update(
      assignments: [
        name.set(name.lower()),
        age.set(21),
        active.set(true),
      ],
      where: age > 18
    )

    #expect(
      SQLRenderer().render(statement)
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

    let statement = users.update(
      assignments: [
        Column<String>(name: "name").set("Biao")
      ],
      mode: .orIgnore
    )

    #expect(
      SQLRenderer().render(statement)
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
      SQLRenderer().render(statement)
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

    let doNothing =
      users
      .insert(columns: ["id", "name", "age"], rows: [[.integer(1), .text("Biao"), .integer(18)]])
      .onConflictDoNothing(columns: ["id"])

    let doUpdate =
      users
      .insert(columns: ["id", "name", "age"], rows: [[.integer(1), .text("Biao"), .integer(18)]])
      .onConflictUpdate(
        columns: ["id"],
        assignments: [
          Column<String>(name: "name").set(Column<String>(name: "name").excluded),
          Column<Int>(name: "age").set(Column<Int>(name: "age").excluded),
        ]
      )

    #expect(
      SQLRenderer().render(doNothing)
        == "INSERT INTO \"users\" (\"id\", \"name\", \"age\") VALUES (1, 'Biao', 18) ON CONFLICT (\"id\") DO NOTHING"
    )
    #expect(
      SQLRenderer().render(doUpdate)
        == "INSERT INTO \"users\" (\"id\", \"name\", \"age\") VALUES (1, 'Biao', 18) ON CONFLICT (\"id\") DO UPDATE SET \"name\" = excluded.\"name\", \"age\" = excluded.\"age\""
    )
  }

  @Test("NULL renders in inserts, updates, and upserts")
  func testNullRendering() async throws {
    let users = TableSchema(
      name: "users",
      columns: [Column<Int>(name: "id").notNull(), Column<String>(name: "notes")],
      primaryKey: ["id"]
    )
    let notes = Column<String>(name: "notes")
    let renderer = SQLRenderer()

    #expect(
      renderer.render(users.insert([.integer(1), .null]))
        == "INSERT INTO \"users\" (\"id\", \"notes\") VALUES (1, NULL)"
    )
    #expect(
      renderer.render(users.update(assignments: [notes.set(nil)]))
        == "UPDATE \"users\" SET \"notes\" = NULL"
    )
    #expect(
      renderer.render(
        users.insert([.integer(1), .text("x")])
          .onConflictUpdate(columns: ["id"], assignments: [notes.set(nil)])
      )
        == "INSERT INTO \"users\" (\"id\", \"notes\") VALUES (1, 'x') ON CONFLICT (\"id\") DO UPDATE SET \"notes\" = NULL"
    )
  }

  @Test("set picks the value or NULL from an optional")
  func testSetWithOptional() async throws {
    let notes = Column<String>(name: "notes")
    let present: String? = "hello"
    let missing: String? = nil

    #expect(notes.set(present) == notes.set("hello"))
    #expect(notes.set(present).value == .literal(.text("hello")))
    #expect(notes.set(missing).value == .literal(.null))
    #expect(notes.set(nil).value == .literal(.null))
  }

  @Test("A NOT NULL column renders optionals without stopping, leaving the check to the database")
  func testSetOptionalOnNotNullColumn() async throws {
    let name = Column<String>(name: "name").notNull()
    let present: String? = "hello"
    let missing: String? = nil

    #expect(name.set(present).value == .literal(.text("hello")))
    #expect(name.set(missing).value == .literal(.null))
    #expect(name.set(nil).value == .literal(.null))
  }
}
