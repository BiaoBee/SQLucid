import Testing

@testable import SQL

/// Statements SQLite would reject stop at the point they are rendered instead of producing
/// invalid SQL.
@Suite("Renderer preconditions")
struct RendererPreconditionTests {
  @Test("CREATE TABLE without columns stops")
  func testCreateTableWithoutColumns() async {
    await #expect(processExitsWith: .failure) {
      _ = SQLRenderer().renderCreateTable(TableSchema(name: "t", columns: []))
    }
  }

  @Test("CREATE TABLE with an unknown primary key column stops")
  func testCreateTableWithUnknownPrimaryKey() async {
    await #expect(processExitsWith: .failure) {
      let schema = TableSchema(
        name: "t", columns: [Column<Int>(name: "a")], primaryKey: ["nope"])
      _ = SQLRenderer().renderCreateTable(schema)
    }
  }

  @Test("CREATE TABLE with an optional primary key column stops")
  func testCreateTableWithOptionalPrimaryKey() async {
    await #expect(processExitsWith: .failure) {
      let schema = TableSchema(
        name: "t", columns: [Column<Int?>(name: "a")], primaryKey: ["a"])
      _ = SQLRenderer().renderCreateTable(schema)
    }
  }

  @Test("CREATE INDEX without columns stops")
  func testCreateIndexWithoutColumns() async {
    await #expect(processExitsWith: .failure) {
      let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
      _ = SQLRenderer().renderCreateIndex(schema.index(name: "i", columns: []))
    }
  }

  @Test("INSERT without rows stops")
  func testInsertWithoutRows() async {
    await #expect(processExitsWith: .failure) {
      let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
      _ = SQLRenderer().render(schema.insert(columns: ["a"], rows: []))
    }
  }

  @Test("INSERT without columns stops")
  func testInsertWithoutColumns() async {
    await #expect(processExitsWith: .failure) {
      let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
      _ = SQLRenderer().render(schema.insert(columns: [String](), rows: [[]]))
    }
  }

  @Test("INSERT with a row of the wrong width stops")
  func testInsertRowWidthMismatch() async {
    await #expect(processExitsWith: .failure) {
      let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
      _ = SQLRenderer().render(schema.insert(columns: ["a", "b"], rows: [[.integer(1)]]))
    }
  }

  @Test("DEFAULT VALUES with ON CONFLICT stops")
  func testDefaultValuesWithUpsert() async {
    await #expect(processExitsWith: .failure) {
      let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
      _ = SQLRenderer().render(schema.insertDefaultValues().onConflictDoNothing())
    }
  }

  @Test("ON CONFLICT DO UPDATE without assignments stops")
  func testUpsertWithoutAssignments() async {
    await #expect(processExitsWith: .failure) {
      let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
      let insert = schema.insert([.integer(1)]).onConflictUpdate(assignments: [])
      _ = SQLRenderer().render(insert)
    }
  }

  @Test("ADD COLUMN with UNIQUE stops")
  func testAddUniqueColumn() async {
    await #expect(processExitsWith: .failure) {
      let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
      _ = SQLRenderer().render(schema.addColumn(Column<Int>(name: "b").unique()))
    }
  }

  @Test("ADD COLUMN with NOT NULL and no default stops")
  func testAddNotNullColumnWithoutDefault() async {
    await #expect(processExitsWith: .failure) {
      let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
      _ = SQLRenderer().render(schema.addColumn(Column<Int>(name: "b")))
    }
  }

  @Test("UPDATE without assignments stops")
  func testUpdateWithoutAssignments() async {
    await #expect(processExitsWith: .failure) {
      let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
      _ = SQLRenderer().render(schema.update(assignments: []))
    }
  }
}

@Suite("Select DSL preconditions")
struct SelectDSLPreconditionTests {
  @Schema(name: "users")
  struct User {
    @Column let id: Int
  }

  @Test("Missing From stops")
  func testMissingFrom() async {
    await #expect(processExitsWith: .failure) {
      _ = Select { Columns { User.id } }
    }
  }

  @Test("Missing Columns stops")
  func testMissingColumns() async {
    await #expect(processExitsWith: .failure) {
      _ = Select { From(User.schema) }
    }
  }

  @Test("Empty Columns stops instead of selecting everything")
  func testEmptyColumns() async {
    await #expect(processExitsWith: .failure) {
      _ = Select {
        Columns {}
        From(User.schema)
      }
    }
  }

  @Test("Empty Where stops")
  func testEmptyWhere() async {
    await #expect(processExitsWith: .failure) {
      _ = Where {}
    }
  }

  @Test("Repeated clauses stop")
  func testRepeatedClauses() async {
    await #expect(processExitsWith: .failure) {
      _ = Select {
        Columns { User.id }
        From(User.schema)
        From(User.schema)
      }
    }
  }
}
