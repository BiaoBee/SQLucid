import Testing
@testable import SQL

@Suite("Expression AST")
struct ExpressionASTTests {
    @Test func builds_an_ast_for_basic_comparisons() async throws {
        let age = Column<Int>(name: "age")
        let expression = age > 18

        #expect(
            expression
                == .comparison(.greaterThan, .column("age"), .literal(.integer(18)))
        )
    }

    @Test func supports_boolean_composition() async throws {
        let age = Column<Int>(name: "age")
        let active = Column<Bool>(name: "active")

        let expression = (age > 18) && (active == true)

        #expect(
            expression
                == .and(
                    .comparison(.greaterThan, .column("age"), .literal(.integer(18))),
                    .comparison(.equals, .column("active"), .literal(.boolean(true)))
                )
        )
    }

    @Test func supports_column_to_column_comparisons() async throws {
        let age = Column<Int>(name: "age")
        let minimumAge = Column<Int>(name: "minimum_age")

        let expression = age >= minimumAge

        #expect(
            expression
                == .comparison(.greaterThanOrEqual, .column("age"), .column("minimum_age"))
        )
    }

    @Test func supports_null_checks_ranges_membership_and_pattern_matching() async throws {
        let age = Column<Int>(name: "age")
        let name = Column<String>(name: "name")
        let nickname = Column<String>(name: "nickname")

        #expect(age.isNull == .isNull(.column("age")))
        #expect(age.isNotNull == .isNotNull(.column("age")))
        #expect(age.between(18, 30) == .between(.column("age"), lower: .literal(.integer(18)), upper: .literal(.integer(30)), negated: false))
        #expect(age.isIn([18, 21, 30]) == .membership(.inList, .column("age"), [.literal(.integer(18)), .literal(.integer(21)), .literal(.integer(30))]))
        #expect(age.isNotIn([17, 19]) == .membership(.notInList, .column("age"), [.literal(.integer(17)), .literal(.integer(19))]))
        #expect(name.like("%Biao%") == .patternMatch(.like, .column("name"), .literal(.text("%Biao%"))))
        #expect(nickname.notLike("admin_%") == .patternMatch(.notLike, .column("nickname"), .literal(.text("admin_%"))))
    }
}

@Suite("Expression Rendering")
struct ExpressionRenderingTests {
    @Test func renders_sql_with_conservative_parentheses() async throws {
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

    @Test func renders_extended_predicates() async throws {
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
    @Test func builds_function_call_expressions() async throws {
        let name = Column<String>(name: "name")
        let nickname = Column<String>(name: "nickname")
        let age = Column<Int>(name: "age")

        #expect(name.lower() == .functionCall(.init(name: .lower, arguments: [.expression(.column("name"))])))
        #expect(name.upper() == .functionCall(.init(name: .upper, arguments: [.expression(.column("name"))])))
        #expect(name.length() == .functionCall(.init(name: .length, arguments: [.expression(.column("name"))])))
        #expect(age.abs() == .functionCall(.init(name: .abs, arguments: [.expression(.column("age"))])))
        #expect(
            name.lower().coalesce(with: nickname.lower()) ==
                .functionCall(
                    .init(
                        name: .coalesce,
                        arguments: [
                            .expression(.functionCall(.init(name: .lower, arguments: [.expression(.column("name"))]))),
                            .expression(.functionCall(.init(name: .lower, arguments: [.expression(.column("nickname"))])))
                        ]
                    )
                )
        )
        #expect(Expression.countAll() == .functionCall(.init(name: .count, arguments: [.star])))
        #expect(age.count() == .functionCall(.init(name: .count, arguments: [.expression(.column("age"))])))
    }

    @Test func renders_function_calls() async throws {
        let name = Column<String>(name: "name")
        let nickname = Column<String>(name: "nickname")
        let age = Column<Int>(name: "age")

        let comparedExpression = Expression.comparison(
            .equals,
            name.lower().coalesce(with: nickname.lower()),
            Expression.literal(.text("biao")).lower()
        )

        let lowerRendered = SQLRenderer().render(name.lower())
        let coalesceRendered = SQLRenderer().render(name.lower().coalesce(with: nickname.lower()))
        let countRendered = SQLRenderer().render(Expression.countAll())
        let absRendered = SQLRenderer().render(age.abs())
        let comparedRendered = SQLRenderer().render(comparedExpression)

        #expect(lowerRendered == "LOWER(\"name\")")
        #expect(coalesceRendered == "COALESCE(LOWER(\"name\"), LOWER(\"nickname\"))")
        #expect(countRendered == "COUNT(*)")
        #expect(absRendered == "ABS(\"age\")")
        #expect(comparedRendered == "(COALESCE(LOWER(\"name\"), LOWER(\"nickname\")) = LOWER('biao'))")
    }
}
