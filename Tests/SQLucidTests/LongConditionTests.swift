import Foundation
import Testing

@testable import SQLucid

/// Runs `body` with the stack of a secondary thread, 512 KB, which is where deep recursion fails.
func onSmallStack<Output: Sendable>(
  _ body: @escaping @Sendable () throws -> Output
) async throws -> Output {
  try await withCheckedThrowingContinuation { continuation in
    let thread = Thread { continuation.resume(with: Result(catching: body)) }
    thread.stackSize = 512 * 1024
    thread.start()
  }
}

/// The most parentheses open at once, which is what SQLite's parser runs out of.
private func deepestNesting(_ sql: String) -> Int {
  var depth = 0
  var deepest = 0
  for byte in sql.utf8 {
    if byte == UInt8(ascii: "(") { depth += 1 }
    if byte == UInt8(ascii: ")") { depth -= 1 }
    deepest = max(deepest, depth)
  }
  return deepest
}

@Suite("Long conditions")
struct LongConditionTests {
  @Schema(name: "items")
  struct Item {
    @Column(.primaryKey) let id: Int
    @Column let n: Int
  }

  @Schema(name: "tags")
  struct Tag {
    @Column(.primaryKey) let id: Int
  }

  enum Place: CaseIterable, Sendable {
    case `where`, having, or, not, orInJoin, join, andChain, orChain

    func render(lines: Int) throws -> SQLStatement {
      let renderer = SQLRenderer()
      let numbers = 0..<lines
      switch self {
      case .where:
        return try renderer.render(
          Query {
            SELECT(*)
            FROM(Item.self)
            WHERE { for i in numbers { Item.n != i } }
          })
      case .having:
        return try renderer.render(
          Query {
            SELECT { Item.id }
            FROM(Item.self)
            GROUP_BY { Item.id }
            HAVING { for i in numbers { Item.id != i } }
          })
      case .or:
        return try renderer.render(
          Query {
            SELECT(*)
            FROM(Item.self)
            WHERE { OR { for i in numbers { Item.n == i } } }
          })
      case .not:
        return try renderer.render(
          Query {
            SELECT(*)
            FROM(Item.self)
            WHERE { NOT { for i in numbers { Item.n == i } } }
          })
      case .orInJoin:
        return try renderer.render(
          Query {
            SELECT { Item.id }
            FROM(Item.self)
            JOIN(Tag.self) { OR { for i in numbers { Tag.id == i } } }
          })
      case .join:
        // A join block can't loop, so this makes what that many written lines would.
        let conditions = JoinConditionBuilder.Conditions(
          first: (Tag.id != 0).node, rest: numbers.dropFirst().map { (Tag.id != $0).node })
        return try renderer.render(SQLExpression<Bool>(conditions.joined))
      case .andChain:
        let chain = numbers.dropFirst().reduce(Item.n != 0) { $0 && Item.n != $1 }
        return try renderer.render(Item.delete(where: chain))
      case .orChain:
        let chain = numbers.dropFirst().reduce(Item.n == 0) { $0 || Item.n == $1 }
        return try renderer.render(Item.update(where: chain) { .n(1) })
      }
    }
  }

  @Test(
    "10,000 conditions render on a small stack, shallow and in order", arguments: Place.allCases)
  func testLongConditions(place: Place) async throws {
    let statement = try await onSmallStack { try place.render(lines: 10_000) }

    let expected = (0..<10_000).map(SQLStatement.Argument.integer)
    // The update's SET value comes before its WHERE.
    #expect(statement.arguments.suffix(expected.count) == expected[...])
    // SQLite on iOS 17 and 18 can fail at 30 levels.
    #expect(deepestNesting(statement.sql) < 20)
  }

  enum Chain: CaseIterable, Sendable {
    case sum, function, not, rightNested, alternating

    func build(depth: Int) -> any Selectable {
      var number = SQLExpression<Int>(Item.n.node)
      var condition = Item.n == 0
      for i in 1..<depth {
        switch self {
        case .sum: number = number + i
        case .function: number = number.abs()
        case .not: condition = !condition
        case .rightNested: condition = Item.n == i && condition
        case .alternating:
          condition = i.isMultiple(of: 2) ? condition && Item.n == i : condition || Item.n == i
        }
      }
      switch self {
      case .sum, .function: return number
      case .not, .rightNested, .alternating: return condition
      }
    }
  }

  @Test("A chain that can't be balanced renders up to the limit", arguments: Chain.allCases)
  func testDeepChain(chain: Chain) async throws {
    let sql = try await onSmallStack { try SQLRenderer().render(chain.build(depth: 190)).sql }
    #expect(!sql.isEmpty)
  }

  @Test("A chain past the limit throws instead of crashing", arguments: Chain.allCases)
  func testTooDeepChain(chain: Chain) async throws {
    await #expect(throws: SQLRenderError.tooDeeplyNested(limit: 200)) {
      try await onSmallStack { try SQLRenderer().render(chain.build(depth: 50_000)).sql }
    }
  }

  @Test("A deep value in an update renders up to the limit, and throws past it")
  func testDeepAssignment() async throws {
    @Sendable func update(depth: Int) throws -> String {
      let value = (1..<depth).reduce(SQLExpression<Int>(Item.n.node)) { sum, i in sum + i }
      return try SQLRenderer().render(Item.update { .n(value) }).sql
    }

    #expect(try await onSmallStack { try update(depth: 190) }.hasPrefix("UPDATE"))
    await #expect(throws: SQLRenderError.tooDeeplyNested(limit: 200)) {
      try await onSmallStack { try update(depth: 50_000) }
    }
  }

  @Test("Up to three conditions keep their shape, and more are paired")
  func testShape() throws {
    let terms = (1...5).map { Column<Int>(name: "n") == $0 }
    let renderer = SQLRenderer()

    #expect(
      try renderer.renderInline(terms[0] && terms[1] && terms[2])
        == #"((("n" = 1) AND ("n" = 2)) AND ("n" = 3))"#)
    #expect(
      try renderer.renderInline(terms[0] || terms[1] || terms[2] || terms[3] || terms[4])
        == #"(((("n" = 1) OR ("n" = 2)) OR (("n" = 3) OR ("n" = 4))) OR ("n" = 5))"#)
    // Only the same operator is regrouped.
    #expect(
      try renderer.renderInline((terms[0] || terms[1]) && terms[2] && terms[3])
        == #"(((("n" = 1) OR ("n" = 2)) AND ("n" = 3)) AND ("n" = 4))"#)
  }
}
