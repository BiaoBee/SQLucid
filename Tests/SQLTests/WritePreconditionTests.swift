import Testing

@testable import SQL

/// Inserts, updates and upserts that SQLite would reject, or accept silently although they are
/// mistakes, stop when they are built. Each test checks the message, so it can't pass because a
/// different precondition fired.
@Suite("Write preconditions")
struct WritePreconditionTests {
  @Test("An insert whose lines are all skipped stops")
  func testInsertAllSkipped() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let a = Column<Int>(name: "a")
      let flag = false
      _ = TableSchema(name: "t", columns: [a]).insert {
        if flag { a.set(1) }
      }
    }
    expectStopMessage(result, "INSERT row 1 sets no column")
  }

  @Test("A multi-row insert of an empty sequence stops")
  func testInsertEmptySequence() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let a = Column<Int>(name: "a")
      _ = TableSchema(name: "t", columns: [a]).insert([Int]()) { a.set($0) }
    }
    expectStopMessage(result, "INSERT needs at least one row")
  }

  @Test("A multi-row insert whose rows set different columns stops")
  func testInsertRowsWithDifferentColumns() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let a = Column<Int>(name: "a")
      let b = Column<Int?>(name: "b")
      _ = TableSchema(name: "t", columns: [a, b]).insert([1, 2]) { value in
        a.set(value)
        if value == 2 { b.set(value) }
      }
    }
    expectStopMessage(result, "every row must set the same columns")
  }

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

  @Test("A column set twice stops in an insert")
  func testInsertColumnSetTwice() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let a = Column<Int>(name: "a")
      _ = TableSchema(name: "t", columns: [a]).insert {
        a.set(1)
        a.set(2)
      }
    }
    expectStopMessage(result, "INSERT sets 'a' more than once")
  }

  @Test("A column set twice stops in an update")
  func testUpdateColumnSetTwice() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let a = Column<Int>(name: "a")
      _ = TableSchema(name: "t", columns: [a]).update {
        a.set(1)
        a.set(2)
      }
    }
    expectStopMessage(result, "UPDATE sets 'a' more than once")
  }

  @Test("A column set twice stops in an upsert")
  func testUpsertColumnSetTwice() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let a = Column<Int>(name: "a")
      let b = Column<Int>(name: "b")
      _ = TableSchema(name: "t", columns: [a, b]).insert { a.set(1) }
        .onConflictUpdate {
          b.set(1)
          b.set(2)
        }
    }
    expectStopMessage(result, "ON CONFLICT DO UPDATE sets 'b' more than once")
  }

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

  @Test("An update value read from another table or alias stops")
  func testUpdateValueFromAnotherTable() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let own = Column<String>(name: "name", table: "t")
      let aliased = Column<String>(name: "name", table: "u")
      _ = TableSchema(name: "t", columns: [own]).update { own.set(aliased.upper()) }
    }
    expectStopMessage(result, "UPDATE on 't' sets 'name' from 'u.name'")
  }

  @Test("excluded outside an upsert stops")
  func testExcludedInUpdate() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let a = Column<Int>(name: "a")
      _ = TableSchema(name: "t", columns: [a]).update { a.set(a.excluded) }
    }
    expectStopMessage(result, "excluded is only readable in onConflictUpdate")
  }

  @Test("An upsert reading excluded through a column of another table stops")
  func testExcludedOfAnotherTable() async {
    let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let a = Column<Int>(name: "a", table: "t")
      let b = Column<Int>(name: "a", table: "other")
      _ = TableSchema(name: "t", columns: [a]).insert { a.set(1) }
        .onConflictUpdate(columns: [a]) { a.set(b.excluded) }
    }
    expectStopMessage(result, "excluded is the row inserted into 't'")
  }

  @Test("An update or upsert whose lines are all skipped stops")
  func testAllSkipped() async {
    let update = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let a = Column<Int>(name: "a")
      let flag = false
      _ = TableSchema(name: "t", columns: [a]).update(where: a > 0) { if flag { a.set(1) } }
    }
    expectStopMessage(update, "UPDATE sets no column")

    let upsert = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let a = Column<Int>(name: "a")
      let flag = false
      _ = TableSchema(name: "t", columns: [a]).insert { a.set(1) }
        .onConflictUpdate { if flag { a.set(2) } }
    }
    expectStopMessage(upsert, "ON CONFLICT DO UPDATE sets no column")
  }

  @Test("A conflict target of another table, or an empty one, stops")
  func testConflictTarget() async {
    let other = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let a = Column<Int>(name: "a")
      let b = Column<Int>(name: "a", table: "other")
      _ = TableSchema(name: "t", columns: [a]).insert { a.set(1) }
        .onConflictDoNothing(columns: [b])
    }
    expectStopMessage(other, "ON CONFLICT on 't' names 'other.a'")

    let empty = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
      let a = Column<Int>(name: "a")
      _ = TableSchema(name: "t", columns: [a]).insert { a.set(1) }.onConflictDoNothing(columns: [])
    }
    expectStopMessage(empty, "ON CONFLICT needs at least one target column")
  }
}
