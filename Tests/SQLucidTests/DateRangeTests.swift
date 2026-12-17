import Foundation
import Testing

@testable import SQLucid

/// The first millisecond of year 1, and the last of 9999, as the formatter writes them.
private let first = -62_135_769_600.0
private let last = 253_402_300_799.999

@Suite("Date range")
struct DateRangeTests {
  @Schema(name: "events")
  struct Event {
    @Column(.primaryKey) let id: Int
    @Column let at: Date
    @Column let endedAt: Date?
  }

  enum Place: CaseIterable, Sendable {
    case expression, inline, insert, laterRow, update, upsert, delete, list, range, fallback
    case createTable, addColumn

    func render(_ date: Date) throws {
      let renderer = SQLRenderer()
      let valid = Date(timeIntervalSince1970: 0)
      switch self {
      case .expression:
        _ = try renderer.render(Event.at == date)
      case .inline:
        _ = try renderer.renderInline(Event.at == date)
      case .insert:
        _ = try renderer.render(Event.insert { .id(1).at(date) })
      case .laterRow:
        _ = try renderer.render(Event.insert([valid, date]) { value in .id(1).at(value) })
      case .update:
        _ = try renderer.render(Event.update { .endedAt(date) })
      case .upsert:
        _ = try renderer.render(
          Event.insert { .id(1).at(valid) }.onConflictUpdate(columns: .id) { .at(date) })
      case .delete:
        _ = try renderer.render(Event.delete(where: Event.at < date))
      case .list:
        _ = try renderer.render(Event.at.isIn([valid, date]))
      case .range:
        _ = try renderer.render(Event.at.between(valid, date))
      case .fallback:
        _ = try renderer.render(Event.endedAt.coalesce(with: date))
      case .createTable:
        let column = Column<Date>(name: "at").default(date)
        _ = try renderer.renderCreateTable(TableSchema(name: "t", columns: [column]))
      case .addColumn:
        _ = try renderer.render(Event.schema.addColumn(Column<Date>(name: "seen"), default: date))
      }
    }
  }

  @Test(
    "A date outside years 1 to 9999 throws wherever a value can go",
    arguments: Place.allCases,
    [
      Double.nan, -Double.nan, .infinity, -.infinity, .greatestFiniteMagnitude, 1e20, -1e20,
      first - 86_400,  // the year before 1, which would be written as year 1
      first - 0.001,
      last + 0.0006,  // would round up to year 10000
      last + 0.001,
    ])
  func testOutOfRange(place: Place, seconds: Double) {
    #expect(throws: SQLRenderError.dateOutOfRange) {
      try place.render(Date(timeIntervalSince1970: seconds))
    }
  }

  @Test("A date inside the range renders wherever a value can go", arguments: Place.allCases)
  func testInRange(place: Place) throws {
    let dates = [
      Date(timeIntervalSince1970: first), Date(timeIntervalSince1970: last), Date.distantPast,
      Date.distantFuture, Date(timeIntervalSince1970: 0), Date(),
    ]
    for date in dates {
      try place.render(date)
    }
  }

  @Test("The edges are written as the first and last milliseconds of years 1 and 9999")
  func testEdges() throws {
    let renderer = SQLRenderer()
    let dates = [first, last].map { Date(timeIntervalSince1970: $0) }

    #expect(
      try renderer.render(Event.at.isIn(dates)).arguments
        == [.text("0001-01-01T00:00:00.000Z"), .text("9999-12-31T23:59:59.999Z")])
  }

  @Test(
    "An edge read back from its text renders again",
    arguments: ["0001-01-01T00:00:00.000Z", "9999-12-31T23:59:59.999Z"])
  func testEdgeReadBack(text: String) throws {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    let date = try #require(formatter.date(from: text))

    #expect(try SQLRenderer().render(Event.at == date).arguments == [.text(text)])
  }

  @Test("An optional date is still NULL when nil")
  func testNil() throws {
    let none: Date? = nil
    let statement = try SQLRenderer().render(Event.update { .endedAt(none) })
    #expect(statement.arguments == [.null])
  }
}
