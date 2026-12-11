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
      _ = SQLRenderer().render(
        InsertStatement<Void>(table: schema, columns: ["a"], rows: []))
    }
  }

  @Test("INSERT without columns stops")
  func testInsertWithoutColumns() async {
    await #expect(processExitsWith: .failure) {
      let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
      _ = SQLRenderer().render(InsertStatement<Void>(table: schema, columns: [], rows: [[]]))
    }
  }

  @Test("INSERT with a row of the wrong width stops")
  func testInsertRowWidthMismatch() async {
    await #expect(processExitsWith: .failure) {
      let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
      _ = SQLRenderer().render(
        InsertStatement<Void>(table: schema, columns: ["a", "b"], rows: [[.integer(1)]]))
    }
  }

  @Test("DEFAULT VALUES with ON CONFLICT stops")
  func testDefaultValuesWithUpsert() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
      _ = SQLRenderer().render(schema.insertDefaultValues().onConflictDoNothing())
    }
    expectStopMessage(result, "DEFAULT VALUES cannot have an ON CONFLICT clause")
  }

  @Test("NaN stops, since SQLite would store NULL")
  func testNaN() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let d = Column<Double>(name: "d")
      _ = SQLRenderer().render(TableSchema(name: "t", columns: [d]).insert { d.set(.nan) })
    }
    expectStopMessage(result, "SQLite can't store NaN")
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

  @Test("UPDATE without assignments stops when rendered")
  func testRenderUpdateWithoutAssignments() async {
    await #expect(processExitsWith: .failure) {
      let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
      _ = SQLRenderer().render(UpdateStatement(table: schema, assignments: []))
    }
  }
}

/// Checks that a process stopped by an exit test printed `fragment`, so a test can't pass because
/// a different precondition fired.
func expectStopMessage(
  _ result: ExitTest.Result?, _ fragment: String,
  sourceLocation: SourceLocation = #_sourceLocation
) {
  let output = String(decoding: result?.standardErrorContent ?? [], as: UTF8.self)
  #expect(output.contains(fragment), "stderr: \(output)", sourceLocation: sourceLocation)
}
