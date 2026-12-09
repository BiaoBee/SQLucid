import Testing

@testable import SQL

@Suite("Query")
struct QueryTests {
  @Schema(name: "users")
  struct User {
    @Column(.primaryKey) let id: Int
    @Column let name: String
    @Column(default: true) let active: Bool
  }

  @Test("SELECT * renders correctly")
  func testSelectAll() async throws {
    let users = TableSchema(
      name: "users",
      columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "name"),
        Column<Int>(name: "age"),
      ],
      primaryKey: ["id"]
    )

    let query = users.select()
    let rendered = SQLRenderer().render(query)

    #expect(rendered == "SELECT * FROM \"users\"")
  }

  @Test("SELECT columns with a WHERE clause renders correctly")
  func testSelectWithWhereClause() async throws {
    let users = TableSchema(
      name: "users",
      columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "name"),
        Column<Int>(name: "age"),
        Column<Bool>(name: "active"),
      ],
      primaryKey: ["id"]
    )

    let id = Column<Int>(name: "id")
    let name = Column<String>(name: "name")
    let active = Column<Bool>(name: "active")

    let query =
      users
      .select([id, name])
      .where((active == true) && (name.like("%Biao%")) && (id > 10))

    let rendered = SQLRenderer().render(query)

    #expect(
      rendered
        == "SELECT \"id\", \"name\" FROM \"users\" WHERE (((\"active\" = TRUE) AND (\"name\" LIKE '%Biao%')) AND (\"id\" > 10))"
    )
  }

  @Test("INNER JOIN with table aliases renders correctly")
  func testInnerJoinWithAliases() async throws {
    let users = TableSchema(
      name: "users",
      columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "name"),
      ],
      primaryKey: ["id"]
    ).aliased("u")

    let posts = TableSchema(
      name: "posts",
      columns: [
        Column<Int>(name: "id"),
        Column<Int>(name: "user_id"),
        Column<String>(name: "title"),
      ],
      primaryKey: ["id"]
    ).aliased("p")

    let query =
      users
      .select([
        users.column(Int.self, "id"),
        users.column(String.self, "name"),
        posts.column(String.self, "title"),
      ])
      .join(posts, on: users.column(Int.self, "id") == posts.column(Int.self, "user_id"))
      .where(posts.column(String.self, "title").like("%Swift%"))

    let rendered = SQLRenderer().render(query)

    #expect(
      rendered
        == "SELECT \"u\".\"id\", \"u\".\"name\", \"p\".\"title\" FROM \"users\" AS \"u\" INNER JOIN \"posts\" AS \"p\" ON (\"u\".\"id\" = \"p\".\"user_id\") WHERE (\"p\".\"title\" LIKE '%Swift%')"
    )
  }

  @Test("selecting accepts an array literal of columns")
  func testSelectingColumnLiteral() async throws {
    let query = Query(from: TableSource(schema: User.schema)).selecting([User.id, User.name])

    #expect(SQLRenderer().render(query) == "SELECT \"id\", \"name\" FROM \"users\"")
  }

  @Test("The builder API can select expressions alongside columns")
  func testBuilderSelectsExpressions() async throws {
    let fromSchema = User.schema.select([User.id, User.name.upper(), Expression.countAll()])
    let fromSource = TableSource(schema: User.schema).select([User.name.lower()])

    #expect(
      SQLRenderer().render(fromSchema)
        == "SELECT \"id\", UPPER(\"name\"), COUNT(*) FROM \"users\""
    )
    #expect(SQLRenderer().render(fromSource) == "SELECT LOWER(\"name\") FROM \"users\"")
  }

  @Test("Select DSL renders SQL-shaped columns, FROM, and WHERE clauses")
  func testSelectDSLRendering() async throws {
    let query = Select {
      Columns {
        User.id
        User.name
      }
      From(User.schema)
      Where {
        User.active == true
        User.name.like("%Swift%")
      }
    }

    let rendered = SQLRenderer().render(query)

    #expect(
      rendered
        == "SELECT \"id\", \"name\" FROM \"users\" WHERE ((\"active\" = TRUE) AND (\"name\" LIKE '%Swift%'))"
    )
  }

  @Test("Select DSL supports expression select items while matching the existing renderer")
  func testSelectDSLWithExpressionSelectItem() async throws {
    let rendered = SQLRenderer().render(
      Select {
        Columns {
          User.id
          User.name.upper()
        }
        From(User.schema)
        Where {
          User.active == true
        }
      }
    )

    #expect(
      rendered
        == "SELECT \"id\", UPPER(\"name\") FROM \"users\" WHERE (\"active\" = TRUE)"
    )
  }
}
