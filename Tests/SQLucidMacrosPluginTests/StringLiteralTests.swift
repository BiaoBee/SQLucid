#if os(macOS) || os(Linux) || os(Windows)
  import SwiftParser
  import SwiftSyntax
  import Testing

  @testable import SQLucidMacrosPlugin

  @Suite("Generated string literals")
  struct StringLiteralTests {
    // Scalars are compared, since `==` on strings treats different scalars as equal.
    @Test(
      "An escaped character next to a joining scalar is still escaped",
      arguments: ["\"", "\\", "\n", "\r", "\t", "\r\n"],
      ["\u{301}", "\u{200D}", "\u{FE0F}", "\u{600}"])
    func testEscapingNextToJoiningScalar(escaped: String, scalar: String) {
      let value = "a\(escaped)\(scalar)b\(scalar)\(escaped)\(escaped)\(scalar)"

      let literal = swiftStringLiteral(value)

      var parser = Parser(literal)
      let expression = ExprSyntax.parse(from: &parser)
      #expect(!expression.hasError)
      #expect(expression.trimmedDescription.utf8.count == literal.utf8.count)
      #expect(
        stringLiteralValue(expression).map { Array($0.unicodeScalars) }
          == Array(value.unicodeScalars)
      )
    }
  }
#endif
