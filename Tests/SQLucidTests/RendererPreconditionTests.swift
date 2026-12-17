import Testing

@testable import SQLucid

/// Statements SQLite would reject stop, or throw, at the point they are rendered instead of
/// producing invalid SQL. Those only the internal API or a hand-written schema can build stop;
/// those that can depend on values throw `SQLRenderError`.
@Suite("Renderer preconditions")
struct RendererPreconditionTests {
  #if os(macOS) || os(Linux) || os(Windows)
    @Test("CREATE TABLE without columns stops")
    func testCreateTableWithoutColumns() async {
      await #expect(processExitsWith: .failure) {
        _ = try? SQLRenderer().renderCreateTable(TableSchema(name: "t", columns: []))
      }
    }
  #endif

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("CREATE TABLE with an unknown primary key column stops")
    func testCreateTableWithUnknownPrimaryKey() async {
      await #expect(processExitsWith: .failure) {
        let schema = TableSchema(
          name: "t", columns: [Column<Int>(name: "a")], primaryKey: ["nope"])
        _ = try? SQLRenderer().renderCreateTable(schema)
      }
    }
  #endif

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("CREATE TABLE with an optional primary key column stops")
    func testCreateTableWithOptionalPrimaryKey() async {
      await #expect(processExitsWith: .failure) {
        let schema = TableSchema(
          name: "t", columns: [Column<Int?>(name: "a")], primaryKey: ["a"])
        _ = try? SQLRenderer().renderCreateTable(schema)
      }
    }
  #endif

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("AUTOINCREMENT on a column that isn't the only primary key stops")
    func testAutoIncrementWithoutPrimaryKey() async {
      let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a").autoIncrement()])
        _ = try? SQLRenderer().renderCreateTable(schema)
      }
      expectStopMessage(result, "AUTOINCREMENT column 'a' must be the only PRIMARY KEY column")
    }
  #endif

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("CREATE INDEX without columns stops")
    func testCreateIndexWithoutColumns() async {
      await #expect(processExitsWith: .failure) {
        _ = SQLRenderer().renderCreateIndex(
          IndexDefinition(name: "i", tableName: "t", columns: []))
      }
    }
  #endif

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("CREATE INDEX on a column of another table stops")
    func testCreateIndexOnAnotherTable() async {
      let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
        _ = schema.index(name: "i", columns: Column<Int>(name: "a", table: "other"))
      }
      expectStopMessage(result, "CREATE INDEX on 't' names 'other.a'")
    }
  #endif

  @Test("INSERT without rows throws")
  func testInsertWithoutRows() throws {
    let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
    #expect(throws: SQLRenderError.noRows) {
      try SQLRenderer().renderInline(InsertStatement<Void>(table: schema, rows: []))
    }
  }

  @Test("INSERT of a row without columns throws")
  func testInsertWithoutColumns() throws {
    let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
    #expect(throws: SQLRenderError.noColumnSet(clause: "INSERT row 1")) {
      try SQLRenderer().renderInline(InsertStatement<Void>(table: schema, rows: [[]]))
    }
  }

  @Test("NaN throws, since SQLite would store NULL")
  func testNaN() throws {
    let d = Column<Double>(name: "d")
    let error = #expect(throws: SQLRenderError.notANumber) {
      try SQLRenderer().renderInline(TableSchema(name: "t", columns: [d]).insert { d.set(.nan) })
    }
    #expect(error?.description == "SQLite can't store NaN: it would become NULL")
  }

  @Test("ADD COLUMN with UNIQUE throws")
  func testAddUniqueColumn() throws {
    let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
    #expect(throws: SQLRenderError.uniqueColumnAdded(column: "b")) {
      try SQLRenderer().render(schema.addColumn(Column<Int>(name: "b").unique(), default: 0))
    }
  }

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("ADD COLUMN with NOT NULL and no default stops")
    func testAddNotNullColumnWithoutDefault() async {
      await #expect(processExitsWith: .failure) {
        _ = try? SQLRenderer().render(
          AlterTableStatement(tableName: "t", operation: .addColumn(Column<Int>(name: "b"))))
      }
    }
  #endif

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("A name with NUL stops, since SQLite would read the SQL only up to it")
    func testNameWithNUL() async {
      let column = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        _ = try? SQLRenderer().renderCreateTable(
          TableSchema(name: "t", columns: [Column<Int>(name: "a\0b")]))
      }
      expectStopMessage(column, "a name can't contain NUL")

      let table = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        _ = SQLRenderer().renderDropTable(name: "t\0")
      }
      expectStopMessage(table, "a name can't contain NUL")

      let alias = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        let a = Column<Int>(name: "a", table: "x\0")
        _ = try? SQLRenderer().renderInline(
          TableSchema(name: "t", columns: [Column<Int>(name: "a")]).select([a]))
      }
      expectStopMessage(alias, "a name can't contain NUL")
    }
  #endif

  @Test("UPDATE without assignments throws")
  func testRenderUpdateWithoutAssignments() throws {
    let schema = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
    #expect(throws: SQLRenderError.noColumnSet(clause: "UPDATE")) {
      try SQLRenderer().renderInline(UpdateStatement(table: schema, assignments: []))
    }
  }
}

#if os(macOS) || os(Linux) || os(Windows)
  /// Checks that a process stopped by an exit test printed `fragment`, so a test can't pass because
  /// a different precondition fired.
  func expectStopMessage(
    _ result: ExitTest.Result?, _ fragment: String,
    sourceLocation: SourceLocation = #_sourceLocation
  ) {
    #expect(result != nil, "the process didn't stop", sourceLocation: sourceLocation)
    // A release build leaves out a precondition's message, so only a debug build can check it.
    #if DEBUG
      let output = String(decoding: result?.standardErrorContent ?? [], as: UTF8.self)
      #expect(output.contains(fragment), "stderr: \(output)", sourceLocation: sourceLocation)
    #endif
  }
#endif
