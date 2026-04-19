import Testing
@testable import SQL

@Suite("Query")
struct QueryTests {
    @Test func renders_select_all_from_table() async throws {
        let users = TableSchema(
            name: "users",
            columns: [
                Column<Int>(name: "id"),
                Column<String>(name: "name"),
                Column<Int>(name: "age")
            ],
            primaryKey: ["id"]
        )

        let query = users.select()
        let rendered = SQLRenderer().render(query)

        #expect(rendered == "SELECT * FROM \"users\"")
    }

    @Test func renders_select_columns_with_where_clause() async throws {
        let users = TableSchema(
            name: "users",
            columns: [
                Column<Int>(name: "id"),
                Column<String>(name: "name"),
                Column<Int>(name: "age"),
                Column<Bool>(name: "active")
            ],
            primaryKey: ["id"]
        )

        let id = Column<Int>(name: "id")
        let name = Column<String>(name: "name")
        let active = Column<Bool>(name: "active")

        let query = users
            .select([id, name])
            .where((active == true) && (name.like("%Biao%")) && (id > 10))

        let rendered = SQLRenderer().render(query)

        #expect(
            rendered
                == "SELECT \"id\", \"name\" FROM \"users\" WHERE (((\"active\" = TRUE) AND (\"name\" LIKE '%Biao%')) AND (\"id\" > 10))"
        )
    }

    @Test func renders_inner_join_with_table_aliases() async throws {
        let users = TableSchema(
            name: "users",
            columns: [
                Column<Int>(name: "id"),
                Column<String>(name: "name")
            ],
            primaryKey: ["id"]
        ).aliased("u")

        let posts = TableSchema(
            name: "posts",
            columns: [
                Column<Int>(name: "id"),
                Column<Int>(name: "user_id"),
                Column<String>(name: "title")
            ],
            primaryKey: ["id"]
        ).aliased("p")

        let query = users
            .select([
                users.column(Int.self, "id"),
                users.column(String.self, "name"),
                posts.column(String.self, "title")
            ])
            .join(posts, on: users.column(Int.self, "id") == posts.column(Int.self, "user_id"))
            .where(posts.column(String.self, "title").like("%Swift%"))

        let rendered = SQLRenderer().render(query)

        #expect(
            rendered
                == "SELECT \"u\".\"id\", \"u\".\"name\", \"p\".\"title\" FROM \"users\" AS \"u\" INNER JOIN \"posts\" AS \"p\" ON (\"u\".\"id\" = \"p\".\"user_id\") WHERE (\"p\".\"title\" LIKE '%Swift%')"
        )
    }
}
