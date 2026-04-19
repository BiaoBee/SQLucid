import Foundation
import Testing
@testable import SQL

@Suite("SQLRepresentable")
struct SQLRepresentableTests {
    @Test func maps_common_swift_types_to_sql_types() async throws {
        #expect(Int.sqlType == .integer)
        #expect(Double.sqlType == .double)
        #expect(String.sqlType == .text)
        #expect(Bool.sqlType == .boolean)
        #expect(Date.sqlType == .timestamp)
        #expect(Data.sqlType == .blob)
    }
}
