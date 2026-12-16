//
//  ArithmeticTests.swift
//  SQLucid
//

import SQLucid
import Testing

@Suite("Arithmetic")
struct ArithmeticTests {
  @Schema(name: "items")
  struct Item {
    @Column(.primaryKey) let id: Int
    @Column let stock: Int
    @Column let sold: Int?
    @Column let price: Double
  }

  private let renderer = SQLRenderer()

  @Test("Each operator takes a value on either side, or two operands")
  func testOperators() throws {
    func inline(_ expression: some Selectable) throws -> String {
      try renderer.renderInline(expression)
    }

    #expect(try inline(Item.stock + 1) == #"("items"."stock" + 1)"#)
    #expect(try inline(1 + Item.stock) == #"(1 + "items"."stock")"#)
    #expect(try inline(Item.stock + Item.id) == #"("items"."stock" + "items"."id")"#)
    #expect(try inline(Item.stock - -1) == #"("items"."stock" - -1)"#)
    #expect(try inline(100 - Item.stock) == #"(100 - "items"."stock")"#)
    #expect(try inline(Item.stock - Item.id) == #"("items"."stock" - "items"."id")"#)
    #expect(try inline(Item.price * 2) == #"("items"."price" * 2.0)"#)
    #expect(try inline(1.5 * Item.price) == #"(1.5 * "items"."price")"#)
    #expect(try inline(Item.price * Item.price) == #"("items"."price" * "items"."price")"#)
    #expect(try inline(Item.stock / 2) == #"("items"."stock" / 2)"#)
    #expect(try inline(100 / Item.stock) == #"(100 / "items"."stock")"#)
    #expect(try inline(Item.stock / Item.id) == #"("items"."stock" / "items"."id")"#)
    #expect(try inline(Item.stock % 2) == #"("items"."stock" % 2)"#)
    #expect(try inline(7 % Item.stock) == #"(7 % "items"."stock")"#)
    #expect(try inline(Item.stock % Item.id) == #"("items"."stock" % "items"."id")"#)
  }

  @Test("A result is optional when a side is, or when it divides by a column or expression")
  func testResultTypes() {
    let _: SQLExpression<Int> = Item.stock + Item.id
    let _: SQLExpression<Int?> = Item.stock + Item.sold
    let _: SQLExpression<Int?> = Item.sold - Item.stock
    let _: SQLExpression<Int?> = Item.sold * Item.sold
    let _: SQLExpression<Int?> = Item.sold + 1
    let _: SQLExpression<Int?> = Item.stock / Item.id
    let _: SQLExpression<Int?> = Item.sold / Item.stock
    let _: SQLExpression<Int?> = Item.stock % Item.sold
    let _: SQLExpression<Int?> = 7 % Item.stock
    let _: SQLExpression<Double?> = 1 / Item.price
    // Dividing by a value keeps the type of the left side.
    let _: SQLExpression<Int> = Item.stock / 2
    let _: SQLExpression<Int> = Item.stock % 2
    let _: SQLExpression<Int?> = Item.sold / 2
    let _: SQLExpression<Int?> = Item.sold % 2
    let _: SQLExpression<Double> = Item.price / 2
    let _: SQLExpression<Double> = Item.stock.asDouble()
    let _: SQLExpression<Double?> = Item.sold.asDouble()
  }

  @Test("Dividing by a value of 0 throws, bound and inline, wherever it is")
  func testDivisionByZero() throws {
    let parts = 0
    let error = SQLRenderError.divisionByZero
    #expect(throws: error) { try renderer.render(Item.stock / parts) }
    #expect(throws: error) { try renderer.renderInline(Item.stock % parts) }
    #expect(throws: error) { try renderer.render(Item.price / -0.0) }
    #expect(throws: error) {
      try renderer.render(Item.update { old in .stock(old.stock / parts + 1) })
    }
    #expect(throws: error) { try renderer.render(Item.delete(where: Item.stock % parts == 1)) }
    #expect(throws: error) {
      try renderer.render(
        Query {
          SELECT(*)
          FROM(Item.self)
          ORDER_BY { (Item.stock / parts).ascending() }
        })
    }
    // Only a divisor matters.
    #expect(try renderer.renderInline(0 / Item.stock) == #"(0 / "items"."stock")"#)
    #expect(try renderer.renderInline(Item.stock * 0) == #"("items"."stock" * 0)"#)
  }

  @Test("Parentheses keep Swift's order of operations")
  func testPrecedence() throws {
    #expect(
      try renderer.renderInline(Item.stock + Item.id * 2 - 3)
        == #"(("items"."stock" + ("items"."id" * 2)) - 3)"#)
    #expect(
      try renderer.renderInline((Item.stock + Item.id) * 2 > 10)
        == #"((("items"."stock" + "items"."id") * 2) > 10)"#)
  }

  @Test("asDouble() mixes an integer with a Double")
  func testAsDouble() throws {
    #expect(
      try renderer.renderInline(Item.price * Item.stock.asDouble())
        == #"("items"."price" * CAST("items"."stock" AS REAL))"#)
  }

  @Test("Values are bound in order, in an update and an upsert")
  func testWrites() throws {
    let update = try renderer.render(
      Item.update(where: Item.stock - 2 >= 0) { old in .stock(old.stock - 1).sold(old.sold + 3) })
    #expect(
      update.sql
        == #"UPDATE "items" SET "stock" = ("items"."stock" - ?), "sold" = ("items"."sold" + ?) WHERE (("items"."stock" - ?) >= ?)"#
    )
    #expect(update.arguments == [.integer(1), .integer(3), .integer(2), .integer(0)])

    let upsert = try renderer.renderInline(
      Item.insert { .id(1).stock(5) }
        .onConflictUpdate(columns: .id) { old, excluded in .stock(old.stock + excluded.stock) })
    #expect(
      upsert
        == #"INSERT INTO "items" ("id", "stock") VALUES (1, 5) ON CONFLICT ("id") DO UPDATE SET "stock" = ("items"."stock" + excluded."stock")"#
    )
  }

  @Test("A value that reads another table inside arithmetic or a cast still throws")
  func testReadsAnotherTable() {
    let other = Item.as("other")
    let error = SQLRenderError.readsAnotherTable(
      clause: "UPDATE", table: "items", column: "stock", reference: "other.stock")
    #expect(throws: error) {
      try renderer.render(Item.update { .stock(Item.stock + other.stock) })
    }
    #expect(throws: SQLRenderError.self) {
      try renderer.render(Item.update { .price(other.stock.asDouble()) })
    }
  }
}
