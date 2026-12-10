import Foundation
import Testing

@testable import SQL

@Suite("Expression AST")
struct ExpressionASTTests {
  @Test("Basic comparisons build an expression AST")
  func testBasicComparisonAST() async throws {
    let age = Column<Int>(name: "age")
    let expression = age > 18

    #expect(
      expression.node
        == .comparison(.greaterThan, .column("age"), .literal(.integer(18)))
    )
  }

  @Test("Boolean composition is supported")
  func testBooleanComposition() async throws {
    let age = Column<Int>(name: "age")
    let active = Column<Bool>(name: "active")

    let expression = (age > 18) && (active == true)

    #expect(
      expression.node
        == .and(
          .comparison(.greaterThan, .column("age"), .literal(.integer(18))),
          .comparison(.equals, .column("active"), .literal(.boolean(true)))
        )
    )
  }

  @Test("Column-to-column comparisons are supported")
  func testColumnToColumnComparisons() async throws {
    let age = Column<Int>(name: "age")
    let minimumAge = Column<Int>(name: "minimum_age")

    let expression = age >= minimumAge

    #expect(
      expression.node
        == .comparison(.greaterThanOrEqual, .column("age"), .column("minimum_age"))
    )
  }

  @Test("Null checks, ranges, membership, and pattern matching are supported")
  func testExtendedPredicateBuilders() async throws {
    let age = Column<Int>(name: "age")
    let name = Column<String>(name: "name")
    let nickname = Column<String>(name: "nickname")

    #expect(age.isNull.node == .isNull(.column("age")))
    #expect(age.isNotNull.node == .isNotNull(.column("age")))
    #expect(
      age.between(18, 30).node
        == .between(
          .column("age"), lower: .literal(.integer(18)), upper: .literal(.integer(30)),
          negated: false))
    #expect(
      age.isIn([18, 21, 30]).node
        == .membership(
          .inList, .column("age"),
          [.literal(.integer(18)), .literal(.integer(21)), .literal(.integer(30))]))
    #expect(
      age.isNotIn([17, 19]).node
        == .membership(
          .notInList, .column("age"), [.literal(.integer(17)), .literal(.integer(19))]))
    #expect(
      name.like("%Biao%").node == .patternMatch(.like, .column("name"), .literal(.text("%Biao%"))))
    #expect(
      nickname.notLike("admin_%").node
        == .patternMatch(.notLike, .column("nickname"), .literal(.text("admin_%"))))
  }
}

@Suite("Expression Rendering")
struct ExpressionRenderingTests {
  @Test("SQL rendering uses conservative parentheses")
  func testConservativeParenthesesRendering() async throws {
    let age = Column<Int>(name: "age")
    let active = Column<Bool>(name: "active")
    let name = Column<String>(name: "name")

    let expression = (age > 18) && ((name == "Biao") || !(active == true))
    let rendered = SQLRenderer().render(expression)

    #expect(
      rendered
        == "((\"age\" > 18) AND ((\"name\" = 'Biao') OR (NOT (\"active\" = TRUE))))"
    )
  }

  @Test("Extended predicates render correctly")
  func testExtendedPredicateRendering() async throws {
    let age = Column<Int>(name: "age")
    let minimumAge = Column<Int>(name: "minimum_age")
    let name = Column<String>(name: "name")
    let nickname = Column<String>(name: "nickname")

    let expression =
      (age >= minimumAge)
      && age.isNotNull
      && age.isIn([18, 21, 30])
      && age.between(18, 40)
      && name.like("%Biao%")
      && nickname.notLike("admin_%")

    let rendered = SQLRenderer().render(expression)

    #expect(
      rendered
        == "((((((\"age\" >= \"minimum_age\") AND (\"age\" IS NOT NULL)) AND (\"age\" IN (18, 21, 30))) AND (\"age\" BETWEEN 18 AND 40)) AND (\"name\" LIKE '%Biao%')) AND (\"nickname\" NOT LIKE 'admin_%'))"
    )
  }
}

@Suite("Function Calls")
struct FunctionCallTests {
  @Test("Function call expressions are built correctly")
  func testFunctionCallExpressions() async throws {
    let name = Column<String>(name: "name")
    let nickname = Column<String>(name: "nickname")
    let age = Column<Int>(name: "age")

    #expect(
      name.lower().node
        == .functionCall(.init(name: .lower, arguments: [.expression(.column("name"))])))
    #expect(
      name.upper().node
        == .functionCall(.init(name: .upper, arguments: [.expression(.column("name"))])))
    #expect(
      name.length().node
        == .functionCall(.init(name: .length, arguments: [.expression(.column("name"))])))
    #expect(
      age.abs().node == .functionCall(.init(name: .abs, arguments: [.expression(.column("age"))])))
    #expect(
      name.lower().coalesce(with: nickname.lower()).node
        == .functionCall(
          .init(
            name: .coalesce,
            arguments: [
              .expression(
                .functionCall(.init(name: .lower, arguments: [.expression(.column("name"))]))),
              .expression(
                .functionCall(.init(name: .lower, arguments: [.expression(.column("nickname"))]))),
            ]
          )
        )
    )
    #expect(COUNT(*).node == .functionCall(.init(name: .count, arguments: [.star])))
    #expect(
      age.count().node
        == .functionCall(.init(name: .count, arguments: [.expression(.column("age"))])))
  }

  @Test("Function calls render correctly")
  func testFunctionCallRendering() async throws {
    let name = Column<String>(name: "name")
    let nickname = Column<String>(name: "nickname")
    let age = Column<Int>(name: "age")

    let comparedExpression = name.lower().coalesce(with: nickname.lower()) == "biao"

    let lowerRendered = SQLRenderer().render(name.lower())
    let coalesceRendered = SQLRenderer().render(name.lower().coalesce(with: nickname.lower()))
    let countRendered = SQLRenderer().render(COUNT(*))
    let absRendered = SQLRenderer().render(age.abs())
    let comparedRendered = SQLRenderer().render(comparedExpression)

    #expect(lowerRendered == "LOWER(\"name\")")
    #expect(coalesceRendered == "COALESCE(LOWER(\"name\"), LOWER(\"nickname\"))")
    #expect(countRendered == "COUNT(*)")
    #expect(absRendered == "ABS(\"age\")")
    #expect(comparedRendered == "(COALESCE(LOWER(\"name\"), LOWER(\"nickname\")) = 'biao')")
  }
}

@Suite("Typed Expressions")
struct TypedExpressionTests {
  let age = Column<Int>(name: "age")
  let name = Column<String>(name: "name")
  let nickname = Column<String>(name: "nickname")
  let active = Column<Bool>(name: "active")
  let score = Column<Double>(name: "score")

  func sql(_ selectable: some Selectable) -> String {
    SQLRenderer().render(selectable)
  }

  @Test("Expressions compare with values, columns, and other expressions")
  func testExpressionComparisons() {
    #expect(sql(name.upper() == "A") == "(UPPER(\"name\") = 'A')")
    #expect(sql(name.upper() != nickname) == "(UPPER(\"name\") <> \"nickname\")")
    #expect(sql(name.upper() == nickname.upper()) == "(UPPER(\"name\") = UPPER(\"nickname\"))")
    #expect(sql(name == nickname.lower()) == "(\"name\" = LOWER(\"nickname\"))")
    #expect(sql(age.count() > 1) == "(COUNT(\"age\") > 1)")
    #expect(sql(age.sum() >= age.max()) == "(SUM(\"age\") >= MAX(\"age\"))")
    #expect(sql(name.length() < 5) == "(LENGTH(\"name\") < 5)")
    #expect(sql(name.length() <= age) == "(LENGTH(\"name\") <= \"age\")")
  }

  @Test("Predicates work on expressions as well as columns")
  func testPredicatesOnExpressions() {
    #expect(sql(name.lower().like("a%")) == "(LOWER(\"name\") LIKE 'a%')")
    #expect(sql(name.lower().notLike("a%")) == "(LOWER(\"name\") NOT LIKE 'a%')")
    #expect(sql(name.lower().isNull) == "(LOWER(\"name\") IS NULL)")
    #expect(sql(name.lower().isIn(["a"])) == "(LOWER(\"name\") IN ('a'))")
    #expect(sql(name.length().between(1, 2)) == "(LENGTH(\"name\") BETWEEN 1 AND 2)")
  }

  @Test("Predicates take columns and expressions as well as values")
  func testPredicatesTakeOperands() {
    #expect(sql(name.like(nickname)) == "(\"name\" LIKE \"nickname\")")
    #expect(sql(name.notLike(nickname.lower())) == "(\"name\" NOT LIKE LOWER(\"nickname\"))")
    #expect(
      sql(age.between(name.length(), age.max()))
        == "(\"age\" BETWEEN LENGTH(\"name\") AND MAX(\"age\"))")
    #expect(sql(age.notBetween(1, 2)) == "(\"age\" NOT BETWEEN 1 AND 2)")
    #expect(
      sql(age.notBetween(age, name.length()))
        == "(\"age\" NOT BETWEEN \"age\" AND LENGTH(\"name\"))")
    #expect(
      sql(age.isIn([name.length(), age.abs()])) == "(\"age\" IN (LENGTH(\"name\"), ABS(\"age\")))")
    #expect(sql(age.isNotIn([age])) == "(\"age\" NOT IN (\"age\"))")
    #expect(sql(age.isIn([1, 2])) == "(\"age\" IN (1, 2))")
    #expect(sql(Column<Data>(name: "body").length()) == "LENGTH(\"body\")")
  }

  @Test("Different numeric types compare with each other")
  func testMixedNumericComparisons() {
    #expect(sql(age.avg() > age) == "(AVG(\"age\") > \"age\")")
    #expect(sql(score >= age) == "(\"score\" >= \"age\")")
    #expect(sql(age.count() != score.max()) == "(COUNT(\"age\") <> MAX(\"score\"))")
  }

  @Test("A custom text type and its optional get the text functions")
  func testCustomTextType() {
    struct Email: SQLText {
      static let sqlType: SQLType = .text
      static func sqlValue(_ value: Email) -> SQLValue { .text("e") }
    }
    let email = Column<Email?>(name: "email")
    let lowered: SQLExpression<Email?> = email.lower()

    #expect(sql(lowered) == "LOWER(\"email\")")
    #expect(sql(email.like("a%")) == "(\"email\" LIKE 'a%')")
  }

  @Test("Functions and predicates have the result types users see")
  func testResultTypes() {
    let email = Column<String?>(name: "email")
    let parentId = Column<Int?>(name: "parent_id")
    let body = Column<Data>(name: "body")
    let attachment = Column<Data?>(name: "attachment")

    // These annotations are the test: a changed result type fails to compile.
    let ints: [SQLExpression<Int>] = [
      age.abs(), age.count(), email.count(), name.length(), body.length(), COUNT(*),
      parentId.coalesce(with: 0), parentId.coalesce(with: age),
    ]
    let optionalInts: [SQLExpression<Int?>] = [
      age.sum(), age.min(), age.max(), parentId.sum(), parentId.min(), parentId.abs(),
      email.length(), attachment.length(), parentId.coalesce(with: parentId),
    ]
    let optionalDoubles: [SQLExpression<Double?>] = [
      age.avg(), parentId.avg(), score.avg(), score.sum(), score.min(), score.max(),
    ]
    let strings: [SQLExpression<String>] = [
      name.lower(), name.upper(), name.coalesce(with: "x"), name.coalesce(with: nickname),
      email.coalesce(with: "x"), email.coalesce(with: name), email.lower().coalesce(with: "x"),
    ]
    let optionalStrings: [SQLExpression<String?>] = [
      name.min(), email.lower(), email.upper(), email.max(), email.coalesce(with: email),
    ]
    let conditions: [SQLExpression<Bool>] = [
      age == 1, age == age, age == score, age == parentId, parentId == age, email == nil,
      email != "x", email.is(nil), email.isNot(name), parentId > 1, name.like("a"),
      email.like(name), age.between(1, 2), age.notBetween(age, age), parentId.isIn([1]),
      age.isIn([parentId]), age.isNull, active && active, !active, active.coalesce(with: false),
    ]

    #expect(ints.count == 8 && optionalInts.count == 9 && optionalDoubles.count == 6)
    #expect(strings.count == 7 && optionalStrings.count == 5 && conditions.count == 20)
  }

  @Test("Function results can be used as inputs to further functions")
  func testNestedFunctions() {
    #expect(sql(name.lower().upper()) == "UPPER(LOWER(\"name\"))")
    #expect(sql(name.length().abs()) == "ABS(LENGTH(\"name\"))")
    #expect(sql(name.length().sum()) == "SUM(LENGTH(\"name\"))")
    #expect(sql(score.avg()) == "AVG(\"score\")")
    #expect(sql(score.abs()) == "ABS(\"score\")")
    #expect(sql(age.min()) == "MIN(\"age\")")
  }

  @Test("Boolean columns combine with conditions")
  func testBooleanColumns() {
    #expect(sql(active && age > 1) == "(\"active\" AND (\"age\" > 1))")
    #expect(sql(age > 1 || active) == "((\"age\" > 1) OR \"active\")")
    #expect(sql(!active) == "(NOT \"active\")")
  }

  @Test("coalesce accepts values, columns, and expressions")
  func testCoalesce() {
    #expect(sql(name.coalesce(with: "x")) == "COALESCE(\"name\", 'x')")
    #expect(sql(name.coalesce(with: nickname)) == "COALESCE(\"name\", \"nickname\")")
    #expect(
      sql(name.coalesce(with: nickname.lower())) == "COALESCE(\"name\", LOWER(\"nickname\"))")
    #expect(sql(name.lower().coalesce(with: "x")) == "COALESCE(LOWER(\"name\"), 'x')")
  }

  @Test("Chained coalesce calls mix fallbacks into one COALESCE, in order")
  func testChainedCoalesce() {
    #expect(
      sql(name.coalesce(with: nickname).coalesce(with: "x"))
        == "COALESCE(\"name\", \"nickname\", 'x')")
    #expect(
      sql(name.coalesce(with: "x").coalesce(with: nickname.upper()).coalesce(with: "y"))
        == "COALESCE(\"name\", 'x', UPPER(\"nickname\"), 'y')")
    // Only the receiver is merged: a COALESCE used as a fallback stays nested.
    #expect(
      sql(name.coalesce(with: nickname.coalesce(with: "x")))
        == "COALESCE(\"name\", COALESCE(\"nickname\", 'x'))")
    // A function of a COALESCE is not a COALESCE, so it isn't merged.
    #expect(
      sql(name.coalesce(with: "x").lower().coalesce(with: "y"))
        == "COALESCE(LOWER(COALESCE(\"name\", 'x')), 'y')")
  }

  @Test("set and where accept any operand of the right type")
  func testStatementsTakeOperands() {
    let users = TableSchema(name: "users", columns: [age, name, active])
    let renderer = SQLRenderer()

    #expect(
      renderer.render(users.update(assignments: [age.set(name.length())], where: active))
        == "UPDATE \"users\" SET \"age\" = LENGTH(\"name\") WHERE \"active\""
    )
    #expect(
      renderer.render(users.delete(where: active)) == "DELETE FROM \"users\" WHERE \"active\"")
    #expect(renderer.render(users.delete()) == "DELETE FROM \"users\"")
    #expect(
      renderer.render(users.update(assignments: [age.set(1)])) == "UPDATE \"users\" SET \"age\" = 1"
    )
    #expect(
      renderer.render(users.select().where(active)) == "SELECT * FROM \"users\" WHERE \"active\"")
  }
}
