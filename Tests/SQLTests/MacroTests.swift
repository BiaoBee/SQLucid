import Testing
@testable import SQL

@Suite("Macros")
struct MacroTests {
    @Schema(name: "users", primaryKey: ["id"], ifNotExists: true)
    struct User {
        let id: Int
        let name: String
        let age: Int?
    }

    @Test func generates_schema_and_columns_from_model_properties() async throws {
        #expect(User.schema.name == "users")
        #expect(User.schema.primaryKey == ["id"])
        #expect(User.schema.ifNotExists)
        #expect(User.schema.columns.count == 3)

        #expect(User.id.name == "id")
        #expect(User.id.sqlType == .integer)
        #expect(User.name.sqlType == .text)
        #expect(User.age.sqlType == .integer)

        let rendered = SQLRenderer().renderCreateTable(User.schema)
        #expect(
            rendered
                == "CREATE TABLE IF NOT EXISTS \"users\" (\"id\" INTEGER NOT NULL, \"name\" TEXT NOT NULL, \"age\" INTEGER, PRIMARY KEY (\"id\"))"
        )
    }

    @Test func generated_columns_work_in_queries() async throws {
        let query = User.schema
            .select([User.id, User.name])
            .where((User.name.like("%Biao%")) && (User.age.isNull))

        let rendered = SQLRenderer().render(query)

        #expect(
            rendered
                == "SELECT \"id\", \"name\" FROM \"users\" WHERE ((\"name\" LIKE '%Biao%') AND (\"age\" IS NULL))"
        )
    }
}
