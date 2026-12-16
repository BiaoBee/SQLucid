import Foundation
import Testing

@testable import SQLucid

@Suite("SQLRepresentable")
struct SQLRepresentableTests {
  @Test("Common Swift types map to SQL types")
  func testCommonTypeMappings() async throws {
    #expect(Int.sqlType == .integer)
    #expect(Double.sqlType == .double)
    #expect(String.sqlType == .text)
    #expect(Bool.sqlType == .boolean)
    #expect(Date.sqlType == .timestamp)
    #expect(Data.sqlType == .blob)
  }

  @Test("An optional maps to its wrapped type, and nil to NULL")
  func testOptional() {
    #expect(Int?.sqlType == .integer)
    #expect(String?.sqlValue("x") == .text("x"))
    #expect(String?.sqlValue(nil) == .null)
  }

  @Test("A column's type decides whether it is nullable")
  func testNullabilityFromType() throws {
    #expect(Column<String?>(name: "a").isNullable)
    #expect(!Column<String>(name: "a").isNullable)
    #expect(
      try SQLRenderer().renderCreateTable(
        TableSchema(name: "t", columns: [Column<Int>(name: "a"), Column<Int?>(name: "b")]))
        == "CREATE TABLE \"t\" (\"a\" INTEGER NOT NULL, \"b\" INTEGER)")
  }
}
