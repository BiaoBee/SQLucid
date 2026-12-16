import Testing

@testable import SQLucid

@Suite("DDL (SQLite)")
struct DDLTests {
  @Test("CREATE TABLE renders constraints and primary key")
  func testCreateTableWithConstraintsAndPrimaryKey() async throws {
    let id = Column<Int>(name: "id")
    let email = Column<String>(name: "email").unique()
    let active = Column<Bool>(name: "active").default(true)
    let age = Column<Int?>(name: "age")  // nullable, because the type is optional

    #expect(active.defaultValue == true)

    let users = TableSchema(
      name: "users",
      columns: [id, email, active, age],
      primaryKey: ["id"],
      ifNotExists: true
    )

    let rendered = try SQLRenderer().renderCreateTable(users)

    #expect(
      rendered
        == "CREATE TABLE IF NOT EXISTS \"users\" (\"id\" INTEGER NOT NULL, \"email\" TEXT NOT NULL UNIQUE, \"active\" INTEGER NOT NULL DEFAULT TRUE, \"age\" INTEGER, PRIMARY KEY (\"id\"))"
    )
  }

  @Test("AUTOINCREMENT renders on the column, in place of the table's PRIMARY KEY")
  func testAutoIncrement() throws {
    let id = Column<Int>(name: "id").autoIncrement()
    let logs = TableSchema(
      name: "logs", columns: [id, Column<String>(name: "text")], primaryKey: ["id"])

    #expect(
      try SQLRenderer().renderCreateTable(logs)
        == "CREATE TABLE \"logs\" (\"id\" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, \"text\" TEXT NOT NULL)"
    )
    #expect(throws: SQLRenderError.autoIncrementColumnAdded(column: "id")) {
      try SQLRenderer().render(logs.addColumn(id, default: 0))
    }
  }

  @Test("CREATE TABLE renders a composite primary key")
  func testCreateTableWithCompositePrimaryKey() async throws {
    let userId = Column<Int>(name: "user_id")
    let role = Column<String>(name: "role")

    let memberships = TableSchema(
      name: "memberships",
      columns: [userId, role],
      primaryKey: ["user_id", "role"]
    )

    let rendered = try SQLRenderer().renderCreateTable(memberships)

    #expect(
      rendered
        == "CREATE TABLE \"memberships\" (\"user_id\" INTEGER NOT NULL, \"role\" TEXT NOT NULL, PRIMARY KEY (\"user_id\", \"role\"))"
    )
  }

  @Test("DROP TABLE statements render correctly")
  func testDropTableStatements() async throws {
    #expect(
      try SQLRenderer().render(.dropTable(name: "users", ifExists: false)) == "DROP TABLE \"users\""
    )
    #expect(
      try SQLRenderer().render(.dropTable(name: "users", ifExists: true))
        == "DROP TABLE IF EXISTS \"users\"")
  }

  @Test("CREATE INDEX and DROP INDEX statements render correctly")
  func testCreateAndDropIndexStatements() async throws {
    let users = TableSchema(
      name: "users",
      columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "email"),
        Column<String>(name: "name"),
      ],
      primaryKey: ["id"]
    )

    let uniqueIndex = users.index(
      name: "idx_users_email",
      columns: Column<String>(name: "email"),
      isUnique: true,
      ifNotExists: true
    )
    let regularIndex = users.index(
      name: "idx_users_name",
      columns: Column<String>(name: "name"), Column<Int>(name: "id")
    )

    #expect(
      try SQLRenderer().render(.createIndex(uniqueIndex))
        == "CREATE UNIQUE INDEX IF NOT EXISTS \"idx_users_email\" ON \"users\" (\"email\")"
    )
    #expect(
      try SQLRenderer().render(.createIndex(regularIndex))
        == "CREATE INDEX \"idx_users_name\" ON \"users\" (\"name\", \"id\")"
    )
    #expect(
      try SQLRenderer().render(.dropIndex(name: "idx_users_email", ifExists: true))
        == "DROP INDEX IF EXISTS \"idx_users_email\""
    )
  }

  @Test("ALTER TABLE statements render correctly")
  func testAlterTableStatements() async throws {
    let users = TableSchema(
      name: "users",
      columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "name"),
      ],
      primaryKey: ["id"]
    )

    let addEmail = users.addColumn(Column<String>(name: "email").default("x"), default: "")
    let addAge = users.addColumn(Column<Int?>(name: "age").default(18))

    #expect(
      try SQLRenderer().render(users.rename(to: "accounts"))
        == "ALTER TABLE \"users\" RENAME TO \"accounts\""
    )
    #expect(
      try SQLRenderer().render(users.renameColumn("name", to: "full_name"))
        == "ALTER TABLE \"users\" RENAME COLUMN \"name\" TO \"full_name\""
    )
    #expect(
      try SQLRenderer().render(addEmail)
        == "ALTER TABLE \"users\" ADD COLUMN \"email\" TEXT NOT NULL DEFAULT ''"
    )
    #expect(
      try SQLRenderer().render(addAge)
        == "ALTER TABLE \"users\" ADD COLUMN \"age\" INTEGER DEFAULT 18"
    )
  }
}
