#if canImport(SQLite3)
  import Foundation
  import SQLite3
  import Testing

  @testable import SQL

  private struct SQLiteError: Error, CustomStringConvertible {
    let description: String
  }

  /// A minimal in-memory database, so tests can check that SQLite accepts the rendered SQL.
  private final class SQLiteDatabase {
    private var handle: OpaquePointer?

    init() throws {
      guard sqlite3_open(":memory:", &handle) == SQLITE_OK else {
        throw SQLiteError(description: "could not open an in-memory database")
      }
    }

    deinit {
      sqlite3_close(handle)
    }

    @discardableResult
    func run(_ sql: String) throws -> [[String?]] {
      var statement: OpaquePointer?
      guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else {
        throw SQLiteError(description: "\(String(cString: sqlite3_errmsg(handle))) in: \(sql)")
      }
      defer { sqlite3_finalize(statement) }

      var rows: [[String?]] = []
      while true {
        switch sqlite3_step(statement) {
        case SQLITE_ROW:
          rows.append(
            (0..<sqlite3_column_count(statement)).map { index in
              sqlite3_column_text(statement, index).map { String(cString: $0) }
            }
          )
        case SQLITE_DONE:
          return rows
        default:
          throw SQLiteError(description: "\(String(cString: sqlite3_errmsg(handle))) in: \(sql)")
        }
      }
    }
  }

  @Suite("SQLite execution")
  struct SQLiteExecutionTests {
    @Schema(name: "users", ifNotExists: true)
    struct User {
      @Column(.primaryKey) let id: Int
      @Column(.unique) let email: String
      @Column(default: "Anonymous") let name: String
      @Column(.nullable) let age: Int
      @Column(default: true) let active: Bool
      @Column(default: nil) let notes: String?
    }

    @Schema(name: "posts")
    struct Post {
      @Column(.primaryKey) let id: Int
      @Column(name: "user_id") let userId: Int
      @Column let title: String
    }

    // The composite primary key example from the README.
    @Schema(primaryKey: ["user_id", "role"])
    struct Membership {
      @Column(name: "user_id") let userId: Int
      @Column let role: String
    }

    @Schema
    struct Reserved {
      @Column let `order`: Int
      @Column let `default`: String
    }

    private let renderer = SQLRenderer()

    private func makeDatabaseWithUsers() throws -> SQLiteDatabase {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(User.schema))
      try database.run(
        renderer.render(
          User.schema.insert(
            columns: [User.id, User.email, User.age],
            rows: [
              [.integer(1), .text("a@example.com"), .integer(30)],
              [.integer(2), .text("b@example.com"), .integer(17)],
            ]
          )
        )
      )
      return database
    }

    @Test("Macro schemas are accepted, and their defaults apply")
    func testMacroSchema() throws {
      let database = try makeDatabaseWithUsers()

      let rows = try database.run("SELECT name, active, notes FROM users WHERE id = 1")

      #expect(rows == [["Anonymous", "1", nil]])
    }

    @Test("Column constraints are enforced")
    func testConstraints() throws {
      let database = try makeDatabaseWithUsers()

      #expect(throws: SQLiteError.self) {
        try database.run(
          renderer.render(
            User.schema.insert(
              columns: [User.id, User.email], rows: [[.integer(3), .text("a@example.com")]])
          )
        )
      }
    }

    @Test("The README composite primary key works and is enforced")
    func testCompositePrimaryKey() throws {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(Membership.schema))

      let insert = renderer.render(Membership.schema.insert([.integer(1), .text("admin")]))
      try database.run(insert)

      #expect(throws: SQLiteError.self) {
        try database.run(insert)
      }
    }

    @Test("Backticked properties make usable columns named after SQL keywords")
    func testReservedWordColumns() throws {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(Reserved.schema))
      try database.run(renderer.render(Reserved.schema.insert([.integer(1), .text("x")])))

      let query = Reserved.schema.select([Reserved.order, Reserved.default])

      #expect(try database.run(renderer.render(query)) == [["1", "x"]])
    }

    @Test("Every DDL statement is accepted")
    func testDDL() throws {
      let database = try SQLiteDatabase()
      let schema = TableSchema(
        name: "items",
        columns: [
          Column<Int>(name: "id").notNull(),
          Column<String>(name: "name").default("it's"),
          Column<Double>(name: "price").default(1.5),
          Column<Date>(name: "created").default(Date(timeIntervalSince1970: 0)),
          Column<Data>(name: "payload").default(Data([0xAB])),
        ],
        primaryKey: ["id"]
      )

      try database.run(renderer.render(.createTable(schema)))
      try database.run(
        renderer.render(.createIndex(schema.index(name: "i", columns: ["name"], isUnique: true))))
      try database.run(renderer.render(.dropIndex(name: "i", ifExists: true)))
      try database.run(renderer.render(.alterTable(schema.addColumn(Column<Int>(name: "extra")))))
      try database.run(renderer.render(.alterTable(schema.renameColumn("extra", to: "more"))))
      try database.run(renderer.render(.alterTable(schema.rename(to: "things"))))
      try database.run("INSERT INTO things (id) VALUES (1)")

      let rows = try database.run("SELECT name, price, created, hex(payload) FROM things")
      #expect(rows == [["it's", "1.5", "1970-01-01T00:00:00.000Z", "AB"]])

      try database.run(renderer.render(.dropTable(name: "things", ifExists: true)))
    }

    @Test("UPDATE, DELETE, and both upsert forms change the expected rows")
    func testDML() throws {
      let database = try makeDatabaseWithUsers()

      try database.run(
        renderer.render(
          User.schema.update(assignments: [User.name.set("Adult")], where: User.age >= 18)))
      #expect(try database.run("SELECT name FROM users WHERE id = 1") == [["Adult"]])
      #expect(try database.run("SELECT name FROM users WHERE id = 2") == [["Anonymous"]])

      let conflicting = User.schema.insert(
        columns: [User.id, User.email], rows: [[.integer(1), .text("new@example.com")]])

      try database.run(renderer.render(conflicting.onConflictDoNothing(columns: ["id"])))
      #expect(try database.run("SELECT email FROM users WHERE id = 1") == [["a@example.com"]])

      try database.run(
        renderer.render(
          conflicting.onConflictUpdate(
            columns: ["id"], assignments: [User.email.set(User.email.excluded)])))
      #expect(try database.run("SELECT email FROM users WHERE id = 1") == [["new@example.com"]])

      try database.run(renderer.render(User.schema.delete(where: User.age < 18)))
      #expect(try database.run("SELECT id FROM users") == [["1"]])
    }

    @Test("NULL can be inserted, including in rows with different missing values")
    func testInsertNull() throws {
      let database = try makeDatabaseWithUsers()

      try database.run(
        renderer.render(
          User.schema.insert(
            columns: [User.id, User.email, User.age, User.notes],
            rows: [
              [.integer(3), .text("c@example.com"), .null, .text("note")],
              [.integer(4), .text("d@example.com"), .integer(40), .null],
            ]
          )
        )
      )

      let rows = try database.run("SELECT id, age, notes FROM users WHERE id >= 3 ORDER BY id")
      #expect(rows == [["3", nil, "note"], ["4", "40", nil]])

      let withNotes = User.schema.select([User.id]).where(User.notes.isNotNull)
      #expect(try database.run(renderer.render(withNotes)) == [["3"]])
    }

    @Test("An explicit NULL overrides a column default")
    func testNullOverridesDefault() throws {
      let database = try SQLiteDatabase()
      let schema = TableSchema(
        name: "t",
        columns: [Column<Int>(name: "id"), Column<String>(name: "label").default("fallback")]
      )
      try database.run(renderer.renderCreateTable(schema))
      try database.run(renderer.render(schema.insert(columns: ["id"], rows: [[.integer(1)]])))
      try database.run(renderer.render(schema.insert([.integer(2), .null])))

      let rows = try database.run("SELECT label FROM t ORDER BY id")

      #expect(rows == [["fallback"], [nil]])
    }

    @Test("A column can be cleared, and set from an optional")
    func testUpdateToNull() throws {
      let database = try makeDatabaseWithUsers()
      let note: String? = "hello"
      let missing: String? = nil

      try database.run(
        renderer.render(
          User.schema.update(assignments: [User.notes.set(note)], where: User.id == 1)))
      #expect(try database.run("SELECT notes FROM users WHERE id = 1") == [["hello"]])

      try database.run(
        renderer.render(
          User.schema.update(assignments: [User.notes.set(missing)], where: User.id == 1)))
      #expect(try database.run("SELECT notes FROM users WHERE id = 1") == [[nil]])

      try database.run(
        renderer.render(User.schema.update(assignments: [User.age.set(nil)], where: User.id == 2)))
      #expect(try database.run("SELECT age FROM users WHERE id = 2") == [[nil]])
    }

    @Test("Upsert can clear a column")
    func testUpsertToNull() throws {
      let database = try makeDatabaseWithUsers()
      try database.run(
        renderer.render(
          User.schema.update(assignments: [User.notes.set("old")], where: User.id == 1)))

      try database.run(
        renderer.render(
          User.schema
            .insert(columns: [User.id, User.email], rows: [[.integer(1), .text("z@example.com")]])
            .onConflictUpdate(columns: ["id"], assignments: [User.notes.set(nil)])
        )
      )

      #expect(try database.run("SELECT notes FROM users WHERE id = 1") == [[nil]])
    }

    @Test("NULL in an integer primary key generates the id")
    func testNullPrimaryKeyGeneratesId() throws {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(Post.schema))

      try database.run(
        renderer.render(
          Post.schema.insert(
            columns: [Post.id, Post.userId, Post.title],
            rows: [[.null, .integer(1), .text("a")], [.null, .integer(1), .text("b")]]
          )
        )
      )

      #expect(
        try database.run("SELECT id, title FROM posts ORDER BY id") == [["1", "a"], ["2", "b"]])
    }

    @Test("SQLite rejects NULL in a NOT NULL column that isn't an integer primary key")
    func testNullInNotNullColumn() throws {
      let database = try makeDatabaseWithUsers()

      #expect(throws: SQLiteError.self) {
        try database.run(
          renderer.render(
            User.schema.insert(columns: [User.id, User.email], rows: [[.integer(9), .null]]))
        )
      }
    }

    @Test("Setting a NOT NULL column to nil fails in the database and changes nothing")
    func testSetNilOnNotNullColumnIsRejected() throws {
      let database = try makeDatabaseWithUsers()
      let missing: String? = nil
      let before = try database.run("SELECT * FROM users ORDER BY id")

      let statements = [
        // The valid notes assignment must be undone along with the rejected one.
        User.schema.update(assignments: [User.notes.set("x"), User.email.set(missing)]),
        User.schema.update(assignments: [User.email.set(nil)], where: User.id == 1),
      ]

      for statement in statements {
        #expect {
          try database.run(renderer.render(statement))
        } throws: { error in
          String(describing: error).contains("NOT NULL constraint failed: users.email")
        }
      }

      #expect(try database.run("SELECT * FROM users ORDER BY id") == before)
    }

    @Test("A rejected NULL leaves an open transaction usable")
    func testRejectedNullInTransaction() throws {
      let database = try makeDatabaseWithUsers()

      try database.run("BEGIN")
      try database.run(
        renderer.render(
          User.schema.update(assignments: [User.notes.set("kept")], where: User.id == 1)))
      #expect(throws: SQLiteError.self) {
        try database.run(renderer.render(User.schema.update(assignments: [User.email.set(nil)])))
      }
      try database.run("COMMIT")

      #expect(
        try database.run("SELECT notes, email FROM users WHERE id = 1") == [
          ["kept", "a@example.com"]
        ])
    }

    @Test("UPDATE OR IGNORE silently skips a NULL in a NOT NULL column")
    func testOrIgnoreSkipsNull() throws {
      let database = try makeDatabaseWithUsers()
      let before = try database.run("SELECT * FROM users ORDER BY id")

      try database.run(
        renderer.render(User.schema.update(assignments: [User.email.set(nil)], mode: .orIgnore)))

      #expect(try database.run("SELECT * FROM users ORDER BY id") == before)
    }

    @Test("UPDATE OR REPLACE turns NULL into the default, or fails when there is none")
    func testOrReplaceWithNull() throws {
      let database = try makeDatabaseWithUsers()
      try database.run(
        renderer.render(
          User.schema.update(assignments: [User.name.set("Named")], where: User.id == 1)))

      try database.run(
        renderer.render(
          User.schema.update(
            assignments: [User.name.set(nil)], where: User.id == 1, mode: .orReplace)))
      #expect(try database.run("SELECT name FROM users WHERE id = 1") == [["Anonymous"]])

      #expect(throws: SQLiteError.self) {
        try database.run(
          renderer.render(
            User.schema.update(
              assignments: [User.email.set(nil)], where: User.id == 1, mode: .orReplace)))
      }
    }

    @Test("Columns allowed by ADD COLUMN are accepted")
    func testAddColumnAccepted() throws {
      let database = try makeDatabaseWithUsers()

      try database.run(
        renderer.render(User.schema.addColumn(Column<Int>(name: "score").notNull().default(0))))
      try database.run(renderer.render(User.schema.addColumn(Column<String>(name: "bio"))))

      #expect(try database.run("SELECT score, bio FROM users WHERE id = 1") == [["0", nil]])
    }

    @Test("Builder queries and the Select DSL return the same rows")
    func testQueries() throws {
      let database = try makeDatabaseWithUsers()

      let builder = User.schema
        .select([User.id, User.email.upper()])
        .where(User.age > 18)
      let dsl = Select {
        Columns {
          User.id
          User.email.upper()
        }
        From(User.schema)
        Where {
          User.age > 18
        }
      }

      let expected: [[String?]] = [["1", "A@EXAMPLE.COM"]]
      #expect(try database.run(renderer.render(builder)) == expected)
      #expect(try database.run(renderer.render(dsl)) == expected)
    }

    @Test("Predicates and aggregates evaluate correctly")
    func testPredicates() throws {
      let database = try makeDatabaseWithUsers()

      func ids(_ predicate: SQL.Expression) throws -> [[String?]] {
        try database.run(renderer.render(User.schema.select([User.id]).where(predicate)))
      }

      #expect(try ids(User.age.between(18, 40)) == [["1"]])
      #expect(try ids(User.id.isIn([2, 3])) == [["2"]])
      #expect(try ids(User.email.like("b%")) == [["2"]])
      #expect(try ids(User.notes.isNull && (User.id == 1)) == [["1"]])
      #expect(try ids(!(User.id == 1)) == [["2"]])

      let count = User.schema.select([SQL.Expression.countAll()])
      #expect(try database.run(renderer.render(count)) == [["2"]])
    }

    @Test("An empty IN list matches nothing")
    func testEmptyInList() throws {
      let database = try makeDatabaseWithUsers()

      let query = User.schema.select().where(User.id.isIn([]))

      #expect(renderer.render(query) == "SELECT * FROM \"users\" WHERE (\"id\" IN ())")
      #expect(try database.run(renderer.render(query)).isEmpty)
    }

    @Test("Joins with aliases return matching rows")
    func testJoin() throws {
      let database = try makeDatabaseWithUsers()
      try database.run(renderer.renderCreateTable(Post.schema))
      try database.run(
        renderer.render(Post.schema.insert([.integer(9), .integer(2), .text("Hi")])))

      let users = User.schema.aliased("u")
      let posts = Post.schema.aliased("p")
      let query =
        users
        .select([users.column(String.self, "email"), posts.column(String.self, "title")])
        .join(posts, on: users.column(Int.self, "id") == posts.column(Int.self, "user_id"))

      #expect(try database.run(renderer.render(query)) == [["b@example.com", "Hi"]])
    }

    @Test("Hostile text and identifiers are stored as plain data")
    func testQuoting() throws {
      let database = try SQLiteDatabase()
      let hostile = "O'Brien'); DROP TABLE \"we\"\"ird\"; --"
      let schema = TableSchema(name: "we\"ird", columns: [Column<String>(name: "c\"ol")])

      try database.run(renderer.renderCreateTable(schema))
      try database.run(renderer.render(schema.insert([.text(hostile)])))

      let column = Column<String>(name: "c\"ol")
      let query = schema.select([column]).where(column == hostile)

      #expect(try database.run(renderer.render(query)) == [[hostile]])
    }

    @Test("Numeric extremes round-trip")
    func testNumericExtremes() throws {
      let database = try SQLiteDatabase()
      let schema = TableSchema(
        name: "n", columns: [Column<Int>(name: "i"), Column<Double>(name: "d")])

      try database.run(renderer.renderCreateTable(schema))
      try database.run(renderer.render(schema.insert([.integer(Int.min), .double(1e300)])))

      let rows = try database.run("SELECT i, d FROM n")
      #expect(rows == [[String(Int.min), "1.0e+300"]])
    }
  }
#endif
