import Foundation
import Testing

@testable import SQL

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
}
