import Testing

@testable import SQLucid

@Suite("Query")
struct QueryTests {
  @Schema(name: "users")
  struct User {
    @Column(.primaryKey) let id: Int
    @Column let name: String
    @Column(default: true) let active: Bool
  }

  @Schema(name: "posts")
  struct Post {
    @Column(.primaryKey) let id: Int
    @Column(name: "user_id") let userId: Int
    @Column let title: String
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
    let rendered = try SQLRenderer().renderInline(query)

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

    let rendered = try SQLRenderer().renderInline(query)

    #expect(
      rendered
        == "SELECT \"id\", \"name\" FROM \"users\" WHERE (((\"active\" = TRUE) AND (\"name\" LIKE '%Biao%')) AND (\"id\" > 10))"
    )
  }

  @Test("INNER JOIN with typed table aliases renders correctly")
  func testInnerJoinWithAliases() async throws {
    let user = User.as("u")
    let post = Post.as("p")

    let query =
      user
      .select([user.id, user.name, post.title])
      .join(post, on: user.id == post.userId)
      .where(post.title.like("%Swift%"))

    #expect(
      try SQLRenderer().renderInline(query)
        == "SELECT \"u\".\"id\", \"u\".\"name\", \"p\".\"title\" FROM \"users\" AS \"u\" INNER JOIN \"posts\" AS \"p\" ON (\"u\".\"id\" = \"p\".\"user_id\") WHERE (\"p\".\"title\" LIKE '%Swift%')"
    )
  }

  @Test("A join without aliases qualifies columns with their table names")
  func testJoinWithoutAliases() async throws {
    let query = User.schema.select([User.name, Post.title]).join(
      Post.self, on: User.id == Post.userId)

    #expect(
      try SQLRenderer().renderInline(query)
        == "SELECT \"users\".\"name\", \"posts\".\"title\" FROM \"users\" INNER JOIN \"posts\" ON (\"users\".\"id\" = \"posts\".\"user_id\")"
    )
  }

  @Test("selecting accepts an array literal of columns")
  func testSelectingColumnLiteral() async throws {
    let query = Query(from: TableSource(schema: User.schema)).selecting([User.id, User.name])

    #expect(
      try SQLRenderer().renderInline(query) == #"SELECT "users"."id", "users"."name" FROM "users""#
    )
  }

  @Test("The builder API can select expressions alongside columns")
  func testBuilderSelectsExpressions() async throws {
    let fromSchema = User.schema.select([User.id, User.name.upper(), COUNT(*)])
    let fromSource = TableSource(schema: User.schema).select([User.name.lower()])

    #expect(
      try SQLRenderer().renderInline(fromSchema)
        == "SELECT \"users\".\"id\", UPPER(\"users\".\"name\"), COUNT(*) FROM \"users\""
    )
    #expect(
      try SQLRenderer().renderInline(fromSource)
        == "SELECT LOWER(\"users\".\"name\") FROM \"users\"")
  }
}
