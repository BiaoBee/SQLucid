import Testing

@testable import SQLucid

/// Inserts, updates and upserts that SQLite would reject, or accept silently although they are
/// mistakes. Those that can depend on values, such as lines skipped by `if`, throw
/// `SQLRenderError` when rendered. Those only the internal untyped writes can make stop when they
/// are built, and each of those tests checks the message, so it can't pass because a different
/// precondition fired.
@Suite("Write preconditions")
struct WritePreconditionTests {
  @Test("An insert whose lines are all skipped throws when rendered")
  func testInsertAllSkipped() throws {
    let a = Column<Int>(name: "a")
    let flag = false
    let insert = TableSchema(name: "t", columns: [a]).insert {
      if flag { a.set(1) }
    }
    let error = #expect(throws: SQLRenderError.noColumnSet(clause: "INSERT row 1")) {
      try SQLRenderer().renderInline(insert)
    }
    #expect(error?.description.hasPrefix("INSERT row 1 sets no column") == true)
  }

  @Test("A multi-row insert of an empty sequence throws when rendered")
  func testInsertEmptySequence() throws {
    let a = Column<Int>(name: "a")
    let insert = TableSchema(name: "t", columns: [a]).insert([Int]()) { a.set($0) }
    #expect(throws: SQLRenderError.noRows) { try SQLRenderer().renderInline(insert) }
  }

  @Test("A multi-row insert whose rows set different columns throws when rendered")
  func testInsertRowsWithDifferentColumns() throws {
    let a = Column<Int>(name: "a")
    let b = Column<Int?>(name: "b")
    let insert = TableSchema(name: "t", columns: [a, b]).insert([1, 2]) { value in
      a.set(value)
      if value == 2 { b.set(value) }
    }
    let error = #expect(
      throws: SQLRenderError.rowsSetDifferentColumns(row: 2, columns: ["a", "b"], firstRow: ["a"])
    ) {
      try SQLRenderer().renderInline(insert)
    }
    #expect(error?.description.hasSuffix("every row must set the same columns") == true)
  }

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("An insert value from a column or expression stops")
    func testInsertFromColumn() async {
      let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        let a = Column<Int>(name: "a")
        let b = Column<Int>(name: "b")
        _ = TableSchema(name: "t", columns: [a, b]).insert {
          a.set(1)
          b.set(a.abs())
        }
      }
      expectStopMessage(result, "INSERT sets 'b' from a column or expression")
    }
  #endif

  @Test("A column set twice throws when an insert is rendered")
  func testInsertColumnSetTwice() throws {
    let a = Column<Int>(name: "a")
    let insert = TableSchema(name: "t", columns: [a]).insert {
      a.set(1)
      a.set(2)
    }
    let error = #expect(throws: SQLRenderError.columnSetTwice(clause: "INSERT", column: "a")) {
      try SQLRenderer().renderInline(insert)
    }
    #expect(error?.description == "INSERT sets 'a' more than once")
  }

  @Test("A column set twice throws when an update is rendered")
  func testUpdateColumnSetTwice() throws {
    let a = Column<Int>(name: "a")
    let update = TableSchema(name: "t", columns: [a]).update {
      a.set(1)
      a.set(2)
    }
    #expect(throws: SQLRenderError.columnSetTwice(clause: "UPDATE", column: "a")) {
      try SQLRenderer().renderInline(update)
    }
  }

  @Test("A column set twice throws when an upsert is rendered")
  func testUpsertColumnSetTwice() throws {
    let a = Column<Int>(name: "a")
    let b = Column<Int>(name: "b")
    let upsert = TableSchema(name: "t", columns: [a, b]).insert { a.set(1) }
      .onConflictUpdate {
        b.set(1)
        b.set(2)
      }
    #expect(
      throws: SQLRenderError.columnSetTwice(clause: "ON CONFLICT DO UPDATE", column: "b")
    ) {
      try SQLRenderer().renderInline(upsert)
    }
  }

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("Inserting into a column of another table stops, in any row")
    func testInsertColumnOfAnotherTable() async {
      let first = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        let a = Column<Int>(name: "a", table: "other")
        _ = TableSchema(name: "t", columns: [Column<Int>(name: "a")]).insert { a.set(1) }
      }
      expectStopMessage(first, "INSERT on 't' sets 'other.a'")

      // Row 2 sets a column of the same name, so only the table check can catch it.
      let later = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        let own = Column<Int>(name: "a", table: "t")
        let other = Column<Int>(name: "a", table: "other")
        _ = TableSchema(name: "t", columns: [own]).insert([1, 2]) { value in
          if value == 1 { own.set(value) } else { other.set(value) }
        }
      }
      expectStopMessage(later, "INSERT on 't' sets 'other.a'")
    }
  #endif

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("Updating a column of another table or alias stops, whatever its value")
    func testUpdateColumnOfAnotherTable() async {
      let fromValue = await #expect(
        processExitsWith: .failure, observing: [\.standardErrorContent]
      ) {
        let a = Column<Int>(name: "a", table: "x")
        _ = TableSchema(name: "t", columns: [Column<Int>(name: "a")])
          .update(where: a > 0) { a.set(1) }
      }
      expectStopMessage(fromValue, "UPDATE on 't' sets 'x.a'")

      let fromExpression = await #expect(
        processExitsWith: .failure, observing: [\.standardErrorContent]
      ) {
        let own = Column<Int>(name: "a", table: "t")
        let aliased = Column<Int>(name: "a", table: "x")
        _ = TableSchema(name: "t", columns: [own]).update { aliased.set(own) }
      }
      expectStopMessage(fromExpression, "UPDATE on 't' sets 'x.a'")

      let optionalFromExpression = await #expect(
        processExitsWith: .failure, observing: [\.standardErrorContent]
      ) {
        let own = Column<Int>(name: "a", table: "t")
        let aliased = Column<Int?>(name: "b", table: "x")
        _ = TableSchema(name: "t", columns: [own]).update { aliased.set(own) }
      }
      expectStopMessage(optionalFromExpression, "UPDATE on 't' sets 'x.b'")
    }
  #endif

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("Upserting a column of another table stops")
    func testUpsertColumnOfAnotherTable() async {
      let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        let a = Column<Int>(name: "a")
        let other = Column<Int>(name: "b", table: "other")
        _ = TableSchema(name: "t", columns: [a]).insert { a.set(1) }
          .onConflictUpdate { other.set(1) }
      }
      expectStopMessage(result, "ON CONFLICT DO UPDATE on 't' sets 'other.b'")
    }
  #endif

  @Test("An update value read from another table or alias throws when rendered")
  func testUpdateValueFromAnotherTable() throws {
    let own = Column<String>(name: "name", table: "t")
    let aliased = Column<String>(name: "name", table: "u")
    let update = TableSchema(name: "t", columns: [own]).update { own.set(aliased.upper()) }
    let error = #expect(
      throws: SQLRenderError.readsAnotherTable(
        clause: "UPDATE", table: "t", column: "name", reference: "u.name")
    ) {
      try SQLRenderer().renderInline(update)
    }
    #expect(
      error?.description
        == "UPDATE on 't' sets 'name' from 'u.name', a column of another table or alias")
  }

  @Test("Table names fold only ASCII, as SQLite does: t and T are one table, é and É two")
  func testTableNamesFoldOnlyASCII() throws {
    let lower = Column<String>(name: "name", table: "t")
    let upper = Column<String>(name: "name", table: "T")
    _ = try SQLRenderer().renderInline(
      TableSchema(name: "t", columns: [lower]).update { lower.set(upper.upper()) })

    let accented = Column<String>(name: "name", table: "é")
    let capital = Column<String>(name: "name", table: "É")
    #expect(
      throws: SQLRenderError.readsAnotherTable(
        clause: "UPDATE", table: "é", column: "name", reference: "É.name")
    ) {
      try SQLRenderer().renderInline(
        TableSchema(name: "é", columns: [accented]).update { accented.set(capital.upper()) })
    }
  }

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("An index on é naming a column of É stops")
    func testIndexOnAnotherTableByCase() async {
      let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        let accented = Column<Int>(name: "a", table: "é")
        let capital = Column<Int>(name: "a", table: "É")
        _ = TableSchema(name: "é", columns: [accented]).index(
          name: "i", columns: [capital], isUnique: false, ifNotExists: false)
      }
      expectStopMessage(result, "CREATE INDEX on 'é' names 'É.a'")
    }
  #endif

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("excluded outside an upsert stops")
    func testExcludedInUpdate() async {
      let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        let a = Column<Int>(name: "a")
        _ = TableSchema(name: "t", columns: [a]).update { a.set(a.excluded) }
      }
      expectStopMessage(result, "excluded is only readable in onConflictUpdate")
    }
  #endif

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("An upsert reading excluded through a column of another table stops")
    func testExcludedOfAnotherTable() async {
      let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        let a = Column<Int>(name: "a", table: "t")
        let b = Column<Int>(name: "a", table: "other")
        _ = TableSchema(name: "t", columns: [a]).insert { a.set(1) }
          .onConflictUpdate(columns: a) { a.set(b.excluded) }
      }
      expectStopMessage(result, "excluded is the row inserted into 't'")
    }
  #endif

  @Test("An update or upsert whose lines are all skipped throws when rendered")
  func testAllSkipped() throws {
    let a = Column<Int>(name: "a")
    let flag = false
    let update = TableSchema(name: "t", columns: [a]).update(where: a > 0) { if flag { a.set(1) } }
    let error = #expect(throws: SQLRenderError.noColumnSet(clause: "UPDATE")) {
      try SQLRenderer().renderInline(update)
    }
    #expect(error?.description == "UPDATE sets no column: every line of its block was skipped")

    let upsert = TableSchema(name: "t", columns: [a]).insert { a.set(1) }
      .onConflictUpdate { if flag { a.set(2) } }
    #expect(throws: SQLRenderError.noColumnSet(clause: "ON CONFLICT DO UPDATE")) {
      try SQLRenderer().renderInline(upsert)
    }
  }

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("A conflict target of another table stops")
    func testConflictTarget() async {
      let other = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        let a = Column<Int>(name: "a")
        let b = Column<Int>(name: "a", table: "other")
        _ = TableSchema(name: "t", columns: [a]).insert { a.set(1) }
          .onConflictDoNothing(columns: b)
      }
      expectStopMessage(other, "ON CONFLICT on 't' names 'other.a'")
    }
  #endif
}
