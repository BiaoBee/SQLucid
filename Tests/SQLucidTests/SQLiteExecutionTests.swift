#if canImport(SQLite3)
  import Foundation
  import SQLite3
  import Testing

  @testable import SQLucid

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

    /// Runs DDL, or SQL with no placeholders.
    @discardableResult
    func run(_ sql: String) throws -> [[String?]] {
      try run(SQLStatement(sql: sql))
    }

    /// Prepares the statement's SQL and binds its arguments, as an app would.
    @discardableResult
    func run(_ rendered: SQLStatement) throws -> [[String?]] {
      let statement = try prepare(rendered.sql)
      defer { sqlite3_finalize(statement) }
      return try step(statement, binding: rendered.arguments, sql: rendered.sql)
    }

    /// Runs every statement in `sql`, as `sqlite3_exec` does in an app. `run` prepares only the
    /// first, so it would never run a statement smuggled in after it.
    func runScript(_ sql: String) throws {
      guard sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK else {
        throw SQLiteError(description: "\(String(cString: sqlite3_errmsg(handle))) in: \(sql)")
      }
    }

    func prepare(_ sql: String) throws -> OpaquePointer? {
      var statement: OpaquePointer?
      guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else {
        throw SQLiteError(description: "\(String(cString: sqlite3_errmsg(handle))) in: \(sql)")
      }
      return statement
    }

    /// Resets the prepared statement, binds the arguments and steps it to the end.
    func step(
      _ statement: OpaquePointer?, binding arguments: [SQLStatement.Argument], sql: String
    ) throws -> [[String?]] {
      sqlite3_reset(statement)
      sqlite3_clear_bindings(statement)
      let parameterCount = Int(sqlite3_bind_parameter_count(statement))
      guard parameterCount == arguments.count else {
        throw SQLiteError(
          description: "\(arguments.count) arguments for \(parameterCount) placeholders in: \(sql)")
      }
      // SQLite copies text and blobs while binding with SQLITE_TRANSIENT.
      let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
      for (offset, argument) in arguments.enumerated() {
        let index = Int32(offset + 1)
        let result: Int32
        switch argument {
        case .integer(let value):
          result = sqlite3_bind_int64(statement, index, Int64(value))
        case .real(let value):
          result = sqlite3_bind_double(statement, index, value)
        case .text(let value):
          let bytes = Array(value.utf8)
          result = sqlite3_bind_text(statement, index, bytes, Int32(bytes.count), transient)
        case .blob(let value):
          result = value.withUnsafeBytes { buffer in
            sqlite3_bind_blob(statement, index, buffer.baseAddress, Int32(buffer.count), transient)
          }
        case .null:
          result = sqlite3_bind_null(statement, index)
        }
        guard result == SQLITE_OK else {
          throw SQLiteError(description: "\(String(cString: sqlite3_errmsg(handle))) in: \(sql)")
        }
      }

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

  /// Scalars that join the character before or after them into one `Character`.
  private let joiningScalars = [
    "\u{301}",  // combining acute accent
    "\u{903}",  // spacing mark
    "\u{94D}",  // virama
    "\u{200C}",  // zero width non-joiner
    "\u{200D}",  // zero width joiner
    "\u{20E3}",  // combining enclosing keycap
    "\u{FE0F}",  // variation selector
    "\u{1F3FB}",  // emoji modifier
    "\u{E0020}",  // tag
    "\u{600}",  // prepend, which joins the character after it
  ]

  @Suite("SQLite execution")
  struct SQLiteExecutionTests {
    @Schema(name: "users", ifNotExists: true)
    struct User {
      @Column(.primaryKey) let id: Int
      @Column(.unique) let email: String
      @Column(default: "Anonymous") let name: String
      @Column let age: Int?
      @Column(default: true) let active: Bool
      @Column(default: nil) let notes: String?
    }

    @Schema(name: "posts")
    struct Post {
      @Column(.primaryKey) let id: Int
      @Column(name: "user_id") let userId: Int
      @Column let title: String
    }

    @Schema(name: "tags")
    struct Tag {
      @Column(name: "owner_id") let ownerId: Int?
      @Column let label: String
    }

    @Schema(name: "employees")
    struct Employee {
      @Column(.primaryKey) let id: Int
      @Column let name: String
      @Column(name: "manager_id") let managerId: Int?
    }

    // The composite primary key example from Docs/Columns.md.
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

    /// Rows below, on and above a boundary of 5, then rows with NULLs. `n`, `label` and `x` each
    /// order the rows the same way against `m`, `alt` and 5.
    @Schema(name: "samples")
    struct Sample {
      @Column(.primaryKey) let id: Int
      @Column let n: Int?
      @Column let m: Int?
      @Column let x: Double?
      @Column let label: String?
      @Column let alt: String?
      @Column let delta: Int?
    }

    @Schema(name: "tickets")
    struct Ticket {
      @Column(.primaryKey, .autoIncrement) let id: Int
      @Column let title: String
    }

    // Every form of fixed date that `default:` takes.
    @Schema(name: "periods")
    struct Period {
      @Column(.primaryKey) let id: Int
      @Column(default: Date(timeIntervalSince1970: 0)) let epoch: Date
      @Column(default: Date.init(timeIntervalSince1970: 1_000.5)) let later: Date
      @Column(default: Foundation.Date(timeIntervalSince1970: -1.5)) let earlier: Foundation.Date
      @Column(default: Date(timeIntervalSinceReferenceDate: +0)) let reference: Date?
      @Column(default: Date.distantPast) let first: Date
      @Column(default: Foundation.Date.distantFuture) let last: Date
      @Column(default: nil) let closed: Date?
    }

    @Schema(name: "folders")
    struct Folder {
      @Column(.primaryKey) let id: Int
      @Column(references: Folder.self, onDelete: .cascade, onUpdate: .cascade) let parent: Int?
    }

    @Schema(name: "files")
    struct File {
      @Column(.primaryKey) let id: Int
      @Column(references: Folder.self, onDelete: .setNull) let folder: Int?
      @Column(default: 1, references: Folder.self, onDelete: .setDefault) let backup: Int
    }

    private let renderer = SQLRenderer()

    private func makeDatabaseWithSamples() throws -> SQLiteDatabase {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(Sample.schema))
      // swift-format-ignore
      try database.run(
        renderer.render(
          Sample.insert([
            Sample(id: 1, n: 4, m: 5, x: 4.5, label: "A", alt: "B", delta: -3),
            Sample(id: 2, n: 5, m: 5, x: 5, label: "B", alt: "B", delta: 0),
            Sample(id: 3, n: 6, m: 5, x: 5.5, label: "C", alt: "B", delta: 3),
            Sample(id: 4, n: nil, m: 5, x: nil, label: nil, alt: nil, delta: nil),
            Sample(id: 5, n: nil, m: 5, x: nil, label: nil, alt: "B", delta: nil),
          ]) { sample in
            .id(sample.id)
            .n(sample.n)
            .m(sample.m)
            .x(sample.x)
            .label(sample.label)
            .alt(sample.alt)
            .delta(sample.delta)
          }
        )
      )
      return database
    }

    /// An insert of NULL into the NOT NULL `email`, which only the untyped initializer can write.
    private func nullEmail(id: Int, mode: InsertMode = .insert) -> InsertStatement<Void> {
      InsertStatement<Void>(
        table: User.schema, rows: [row(["id": .integer(id), "email": .null])], mode: mode)
    }

    /// A row of untyped values, in the order given.
    private func row(_ values: KeyValuePairs<String, SQLValue>) -> [ColumnAssignment] {
      values.map { ColumnAssignment(column: $0.key, table: nil, value: .literal($0.value)) }
    }

    private func makeDatabaseWithUsers() throws -> SQLiteDatabase {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(User.schema))
      // swift-format-ignore
      try database.run(
        renderer.render(
          User.insert([(1, "a@example.com", 30), (2, "b@example.com", 17)]) { user in
            .id(user.0)
            .email(user.1)
            .age(user.2)
          }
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

      // swift-format-ignore
      #expect(throws: SQLiteError.self) {
        try database.run(
          renderer.render(
            User.insert {
              .id(3)
              .email("a@example.com")
            }
          )
        )
      }
    }

    @Test("The documented composite primary key works and is enforced")
    func testCompositePrimaryKey() throws {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(Membership.schema))

      // swift-format-ignore
      let insert = try renderer.render(
        Membership.insert {
          .userId(1)
          .role("admin")
        })
      try database.run(insert)

      #expect(throws: SQLiteError.self) {
        try database.run(insert)
      }
    }

    @Test("Backticked properties make usable columns named after SQL keywords")
    func testReservedWordColumns() throws {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(Reserved.schema))
      // swift-format-ignore
      try database.run(
        renderer.render(
          Reserved.insert {
            .order(1)
            .default("x")
          }))

      let query = Reserved.schema.select([Reserved.order, Reserved.default])

      #expect(try database.run(renderer.render(query)) == [["1", "x"]])
    }

    @Test("Every DDL statement is accepted")
    func testDDL() throws {
      let database = try SQLiteDatabase()
      let schema = TableSchema(
        name: "items",
        columns: [
          Column<Int>(name: "id"),
          Column<String>(name: "name").default("it's"),
          Column<Double>(name: "price").default(1.5),
          Column<Date>(name: "created").default(Date(timeIntervalSince1970: 0)),
          Column<Data>(name: "payload").default(Data([0xAB])),
        ],
        primaryKey: ["id"]
      )

      try database.run(renderer.render(.createTable(schema)))
      try database.run(
        renderer.render(
          .createIndex(
            schema.index(name: "i", columns: Column<String>(name: "name"), isUnique: true))))
      try database.run(renderer.render(.dropIndex(name: "i", ifExists: true)))
      try database.run(renderer.render(.alterTable(schema.addColumn(Column<Int?>(name: "extra")))))
      try database.run(renderer.render(.alterTable(schema.renameColumn("extra", to: "more"))))
      try database.run(renderer.render(.alterTable(schema.rename(to: "things"))))
      try database.run("INSERT INTO things (id) VALUES (1)")

      let rows = try database.run("SELECT name, price, created, hex(payload) FROM things")
      #expect(rows == [["it's", "1.5", "1970-01-01T00:00:00.000Z", "AB"]])

      try database.run(renderer.render(.dropTable(name: "things", ifExists: true)))
    }

    @Test("Each fixed Date default is stored as ISO 8601 text")
    func testDateDefaults() throws {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(Period.schema))
      try database.run(renderer.render(Period.insert { .id(1) }))

      let rows = try database.run(
        "SELECT epoch, later, earlier, reference, first, last, closed FROM periods")
      #expect(
        rows == [
          [
            "1970-01-01T00:00:00.000Z", "1970-01-01T00:16:40.500Z", "1969-12-31T23:59:58.500Z",
            "2001-01-01T00:00:00.000Z", "0001-01-01T00:00:00.000Z", "4001-01-01T00:00:00.000Z",
            nil,
          ]
        ])
    }

    // The settings are explicit, since their defaults differ between SQLite builds. These pin what
    // the warning on `rename(to:)` says.
    @Test(
      "Renaming a table updates references, views and triggers only with legacy_alter_table off",
      arguments: [false, true], [false, true])
    func testRenameReferencedTable(legacy: Bool, foreignKeys: Bool) throws {
      let database = try SQLiteDatabase()
      try database.run("PRAGMA legacy_alter_table = \(legacy ? "ON" : "OFF")")
      try database.run("PRAGMA foreign_keys = \(foreignKeys ? "ON" : "OFF")")
      try database.run(renderer.renderCreateTable(Folder.schema))
      try database.run(renderer.renderCreateTable(File.schema))
      try database.run("CREATE VIEW folder_ids AS SELECT id FROM folders")
      try database.run(
        "CREATE TRIGGER file_deleted AFTER DELETE ON files BEGIN DELETE FROM folders WHERE 0; END")

      try database.run(renderer.render(Folder.schema.rename(to: "directories")))

      func referencedTables(from table: String) throws -> Set<String?> {
        let sql = "SELECT \"table\" FROM pragma_foreign_key_list('\(table)')"
        return Set(try database.run(sql).map(\.[0]))
      }
      let referenced = legacy && !foreignKeys ? "folders" : "directories"
      #expect(try referencedTables(from: "files") == [referenced])
      #expect(try referencedTables(from: "directories") == [referenced])

      let named = legacy ? "folders" : "directories"
      for name in ["folder_ids", "file_deleted"] {
        let sql = try database.run("SELECT sql FROM sqlite_master WHERE name = '\(name)'")
        #expect(sql.first?.first??.contains(named) == true)
      }
    }

    @Test("Turning legacy_alter_table off keeps a rename whole, inside a transaction too")
    func testRenameWorkaround() throws {
      let database = try SQLiteDatabase()
      // Apple's defaults, under which a plain rename breaks all three.
      try database.run("PRAGMA legacy_alter_table = ON")
      try database.run("PRAGMA foreign_keys = OFF")
      try database.run(renderer.renderCreateTable(Folder.schema))
      try database.run(renderer.renderCreateTable(File.schema))
      try database.run("CREATE VIEW folder_ids AS SELECT id FROM folders")

      try database.run("BEGIN")
      try database.run("PRAGMA legacy_alter_table = OFF")
      try database.run(renderer.render(Folder.schema.rename(to: "directories")))
      try database.run("COMMIT")

      try database.run("PRAGMA foreign_keys = ON")
      try database.run("INSERT INTO directories (id) VALUES (1)")
      try database.run("INSERT INTO files (id, folder) VALUES (1, 1)")
      #expect(try database.run("SELECT id FROM folder_ids") == [["1"]])
    }

    @Test("A column name can't end its quotes and add a statement")
    func testIdentifierCannotAddStatement() throws {
      let database = try makeDatabaseWithUsers()
      let name = "x\"\u{301}); DROP TABLE users; --"
      let table = TableSchema(name: "imported", columns: [Column<String>(name: name)])

      try database.runScript(renderer.renderCreateTable(table))

      let tables = try database.run("SELECT name FROM sqlite_master WHERE type = 'table'")
      #expect(Set(tables.map(\.[0])) == ["users", "imported"])
    }

    @Test("A column name can't make a query read another table")
    func testIdentifierCannotReadAnotherTable() throws {
      let database = try makeDatabaseWithUsers()
      try database.run("CREATE TABLE secrets (token TEXT)")
      try database.run("INSERT INTO secrets VALUES ('hunter2')")
      let column = Column<String>(name: "token\"\u{301} FROM secrets --")

      let query = try renderer.render(User.schema.select([column]))

      // SQLite reads an unknown name in double quotes as text, or rejects it, depending on how it
      // was built. Either way the secret must stay out of the result.
      let rows = (try? database.run(query)) ?? []
      #expect(!rows.joined().contains("hunter2"))
    }

    // Bytes are compared, since `==` on strings treats different scalars as equal.
    @Test(
      "A quote next to a joining scalar round trips as a name, an alias, a value and a default",
      arguments: ["\"", "'"], joiningScalars)
    func testQuoteNextToJoiningScalar(quote: String, scalar: String) throws {
      let database = try SQLiteDatabase()
      let text = "a\(quote)\(scalar)b\(scalar)\(quote)\(quote)\(scalar)"
      let bytes = Array(text.utf8)
      let column = Column<String>(name: text, table: text).default(text)
      let table = TableSchema(name: text, columns: [column])

      try database.runScript(renderer.renderCreateTable(table))
      try database.run(renderer.render(InsertDefaultValuesStatement(table: table, mode: .insert)))

      let names = try database.run("SELECT name FROM sqlite_master")
      #expect(names.first?.first??.utf8.map { $0 } == bytes)
      let stored = try database.run(renderer.render(table.select([column])))
      #expect(stored.first?.first??.utf8.map { $0 } == bytes)

      let aliased = Column<String>(name: text, table: "\(text)2")
      let throughAlias = try database.run(
        renderer.render(table.aliased("\(text)2").select([aliased])))
      #expect(throughAlias.first?.first??.utf8.map { $0 } == bytes)

      let inline = try database.run("SELECT \(renderer.renderInline(.literal(.text(text))))")
      #expect(inline.first?.first??.utf8.map { $0 } == bytes)
    }

    @Test("SQLite runs conditions of 10,000 lines and chains")
    func testLongConditions() async throws {
      let database = try makeDatabaseWithUsers()
      let queries = try await onSmallStack {
        let renderer = SQLRenderer()
        let numbers = 2..<10_002
        return [
          try renderer.render(
            Query {
              SELECT { User.id }
              FROM(User.self)
              WHERE { OR { for i in numbers { User.id == i } } }
            }),
          try renderer.render(
            Query {
              SELECT { User.id }
              FROM(User.self)
              WHERE { for i in numbers { User.id != i } }
            }),
          // Lines on aggregates: SQLite moves the others into WHERE and nests them again.
          try renderer.render(
            Query {
              SELECT { User.id }
              FROM(User.self)
              GROUP_BY { User.id }
              HAVING { for i in numbers { COUNT(*) != i } }
            }),
          try renderer.render(
            User.delete(where: numbers.dropFirst().reduce(User.id == 2) { $0 || User.id == $1 })),
        ]
      }

      #expect(try database.run(queries[0]) == [["2"]])
      #expect(try database.run(queries[1]) == [["1"]])
      #expect(try database.run(queries[2]) == [["1"], ["2"]])
      try database.run(queries[3])
      #expect(try database.run("SELECT id FROM users") == [["1"]])
    }

    @Test("Regrouping AND and OR keeps the result for every mix of true, false and NULL")
    func testRegroupingKeepsResults() throws {
      let database = try SQLiteDatabase()
      let values: [(node: SQLucid.Expression, sql: String)] = [
        (.literal(.boolean(true)), "1"), (.literal(.boolean(false)), "0"),
        (.literal(.null), "NULL"),
      ]
      // 3 to the power of 6: every chain of six terms.
      for code in 0..<729 {
        var picked: [(node: SQLucid.Expression, sql: String)] = []
        var rest = code
        for _ in 0..<6 {
          picked.append(values[rest % 3])
          rest /= 3
        }
        let and = picked.dropFirst().reduce(picked[0].node) { .and($0, $1.node) }
        let or = picked.dropFirst().reduce(picked[0].node) { .or($0, $1.node) }
        let sql = picked.map(\.sql)
        let rows = try database.run(
          """
          SELECT \(renderer.renderInline(and)) IS (\(sql.joined(separator: " AND "))),
            \(renderer.renderInline(or)) IS (\(sql.joined(separator: " OR ")))
          """)
        #expect(rows == [["1", "1"]], "\(sql)")
      }
    }

    @Test("Dates across the whole range sort in SQLite as they do in Swift")
    func testDateRangeSorts() throws {
      let database = try SQLiteDatabase()
      try database.run("CREATE TABLE moments (n INTEGER, at TEXT)")
      // The edges, both sides of the switch to the Gregorian calendar, and now.
      let seconds = [
        -62_135_769_600, -62_135_769_599.999, -12_219_292_800.001, -12_219_292_800, -0.001, 0,
        1_797_400_000, 64_092_211_200, 253_402_300_799.998, 253_402_300_799.999,
      ]
      for (index, value) in seconds.enumerated().reversed() {
        let text = try renderer.renderInline(
          .literal(.timestamp(Date(timeIntervalSince1970: value))))
        try database.run("INSERT INTO moments VALUES (\(index), \(text))")
      }

      let sorted = try database.run("SELECT n FROM moments ORDER BY at")
      #expect(sorted == seconds.indices.map { [String($0)] })
    }

    @Test("UPDATE, DELETE, and both upsert forms change the expected rows")
    func testDML() throws {
      let database = try makeDatabaseWithUsers()

      try database.run(
        renderer.render(
          User.update(where: User.age >= 30) { .name("Adult") }))
      #expect(try database.run("SELECT name FROM users WHERE id = 1") == [["Adult"]])
      #expect(try database.run("SELECT name FROM users WHERE id = 2") == [["Anonymous"]])

      // swift-format-ignore
      let conflicting = User.insert {
        .id(1)
        .email("new@example.com")
      }

      try database.run(renderer.render(conflicting.onConflictDoNothing(columns: .id)))
      #expect(try database.run("SELECT email FROM users WHERE id = 1") == [["a@example.com"]])

      try database.run(
        renderer.render(
          conflicting.onConflictUpdate(columns: .id) { _, excluded in
            .email(excluded.email)
          }))
      #expect(try database.run("SELECT email FROM users WHERE id = 1") == [["new@example.com"]])

      // old is the row already in the table, excluded the one the insert tried to write.
      // swift-format-ignore
      try database.run(
        renderer.render(
          User.insert { .id(1).email("newer@example.com").name("Ada") }
            .onConflictUpdate { old, excluded in
              .name(excluded.name.upper())
              .notes(old.email.coalesce(with: excluded.email))
              .email(excluded.email.lower())
            }))
      #expect(
        try database.run("SELECT name, notes, email FROM users WHERE id = 1")
          == [["ADA", "new@example.com", "newer@example.com"]])

      // Ages are 30 and 17, so both conditions sit on their boundary.
      try database.run(renderer.render(User.delete(where: User.age <= 17)))
      #expect(try database.run("SELECT id FROM users") == [["1"]])
    }

    @Test("NULL can be inserted, including in rows with different missing values")
    func testInsertNull() throws {
      let database = try makeDatabaseWithUsers()

      let users: [(Int, String, Int?, String?)] = [
        (3, "c@example.com", nil, "note"), (4, "d@example.com", 40, nil),
      ]
      // swift-format-ignore
      try database.run(
        renderer.render(
          User.insert(users) { user in
            .id(user.0)
            .email(user.1)
            .age(user.2)
            .notes(user.3)
          }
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
        columns: [Column<Int>(name: "id"), Column<String?>(name: "label").default("fallback")]
      )
      try database.run(renderer.renderCreateTable(schema))
      let id = Column<Int>(name: "id")
      let label = Column<String?>(name: "label")
      try database.run(renderer.render(schema.insert { id.set(1) }))
      try database.run(
        renderer.render(
          schema.insert {
            id.set(2)
            label.set(nil)
          }))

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
          User.update(where: User.id == 1) { .notes(note) }))
      #expect(try database.run("SELECT notes FROM users WHERE id = 1") == [["hello"]])

      try database.run(
        renderer.render(
          User.update(where: User.id == 1) { .notes(missing) }))
      #expect(try database.run("SELECT notes FROM users WHERE id = 1") == [[nil]])

      try database.run(
        renderer.render(User.update(where: User.id == 2) { .age(nil) }))
      #expect(try database.run("SELECT age FROM users WHERE id = 2") == [[nil]])
    }

    @Test("Upsert can clear a column")
    func testUpsertToNull() throws {
      let database = try makeDatabaseWithUsers()
      try database.run(
        renderer.render(
          User.update(where: User.id == 1) { .notes("old") }))

      // swift-format-ignore
      try database.run(
        renderer.render(
          User
            .insert {
              .id(1)
              .email("z@example.com")
            }
            .onConflictUpdate(columns: .id) { .notes(nil) }
        )
      )

      #expect(try database.run("SELECT notes FROM users WHERE id = 1") == [[nil]])
    }

    @Test("Leaving out an integer primary key generates the id")
    func testOmittedPrimaryKeyGeneratesId() throws {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(Post.schema))

      // swift-format-ignore
      try database.run(
        renderer.render(
          Post.insert(["a", "b"]) { title in
            .userId(1)
            .title(title)
          }))

      #expect(
        try database.run("SELECT id, title FROM posts ORDER BY id") == [["1", "a"], ["2", "b"]])
    }

    @Test("SQLite rejects NULL in a NOT NULL column that isn't an integer primary key")
    func testNullInNotNullColumn() throws {
      let database = try makeDatabaseWithUsers()

      #expect(throws: SQLiteError.self) {
        try database.run(
          renderer.render(
            nullEmail(id: 9))
        )
      }
    }

    // A typed insert can't send NULL to a NOT NULL column, and neither can `set(nil)`. A condition
    // on an optional column still can, when stored with `set`. These pin how
    // SQLite then behaves, through the internal untyped initializer.

    @Test("A rejected NULL leaves an open transaction usable")
    func testRejectedNullInTransaction() throws {
      let database = try makeDatabaseWithUsers()

      try database.run("BEGIN")
      try database.run(
        renderer.render(
          User.update(where: User.id == 1) { .notes("kept") }))
      #expect(throws: SQLiteError.self) {
        try database.run(
          renderer.render(
            nullEmail(id: 9)))
      }
      try database.run("COMMIT")

      #expect(
        try database.run("SELECT id, notes FROM users ORDER BY id") == [
          ["1", "kept"], ["2", nil],
        ])
    }

    @Test("INSERT OR IGNORE silently skips a row with NULL in a NOT NULL column")
    func testOrIgnoreSkipsNull() throws {
      let database = try makeDatabaseWithUsers()
      let before = try database.run("SELECT * FROM users ORDER BY id")

      try database.run(
        renderer.render(
          nullEmail(id: 9, mode: .orIgnore)))

      #expect(try database.run("SELECT * FROM users ORDER BY id") == before)
    }

    @Test("INSERT OR REPLACE turns NULL into the default, or fails when there is none")
    func testOrReplaceWithNull() throws {
      let database = try makeDatabaseWithUsers()

      try database.run(
        renderer.render(
          InsertStatement<Void>(
            table: User.schema,
            rows: [row(["id": .integer(9), "email": .text("c@example.com"), "name": .null])],
            mode: .orReplace)))
      #expect(try database.run("SELECT name FROM users WHERE id = 9") == [["Anonymous"]])

      #expect(throws: SQLiteError.self) {
        try database.run(
          renderer.render(
            nullEmail(id: 10, mode: .orReplace)))
      }
    }

    @Test("An index written with leading dots is created and enforced")
    func testTypedIndex() throws {
      let database = try makeDatabaseWithUsers()

      try database.run(
        renderer.render(.createIndex(User.index(name: "users_name_age", columns: .name, .age))))
      try database.run(
        renderer.render(
          .createIndex(User.index(name: "users_age", columns: .age, isUnique: true))))

      #expect(
        try database.run(
          "SELECT name FROM sqlite_master WHERE type = 'index' AND name LIKE 'users_%' ORDER BY name"
        )
          == [["users_age"], ["users_name_age"]])
      #expect(throws: SQLiteError.self) {
        try database.run(renderer.render(User.insert { .id(3).email("c@example.com").age(30) }))
      }
    }

    @Test("An update builds on the old row, and every line reads it before the update")
    func testUpdateFromOldRow() throws {
      let database = try makeDatabaseWithUsers()

      // Swaps name and email: the second line reads the old name, not the one the first set.
      // swift-format-ignore
      try database.run(
        renderer.render(
          User.update(where: User.id == 1) { old in
            .name(old.email)
            .email(old.name.upper())
          }))
      try database.run(renderer.render(User.update { old in .age(old.age.coalesce(with: 0)) }))

      #expect(
        try database.run("SELECT name, email, age FROM users ORDER BY id")
          == [["a@example.com", "ANONYMOUS", "30"], ["Anonymous", "b@example.com", "17"]])
    }

    @Test("Columns allowed by ADD COLUMN are accepted")
    func testAddColumnAccepted() throws {
      let database = try makeDatabaseWithUsers()

      try database.run(
        renderer.render(User.schema.addColumn(Column<Int>(name: "score"), default: 0)))
      try database.run(renderer.render(User.schema.addColumn(Column<String?>(name: "bio"))))

      #expect(try database.run("SELECT score, bio FROM users WHERE id = 1") == [["0", nil]])
    }

    @Test("Builder queries and the query DSL return the same rows")
    func testQueries() throws {
      let database = try makeDatabaseWithUsers()

      let builder = User.schema
        .select([User.id, User.email.upper()])
        .where(User.age > 18)
      let dsl = Query {
        SELECT {
          User.id
          User.email.upper()
        }
        FROM(User.self)
        WHERE {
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

      func ids(_ predicate: SQLExpression<Bool>) throws -> [[String?]] {
        try database.run(renderer.render(User.schema.select([User.id]).where(predicate)))
      }

      #expect(try ids(User.age.between(18, 40)) == [["1"]])
      #expect(try ids(User.id.isIn([2, 3])) == [["2"]])
      #expect(try ids(User.email.like("b%")) == [["2"]])
      #expect(try ids(User.notes.isNull && (User.id == 1)) == [["1"]])
      #expect(try ids(!(User.id == 1)) == [["2"]])

      let count = User.schema.select([COUNT(*)])
      #expect(try database.run(renderer.render(count)) == [["2"]])

      // Comparing computed expressions needs real function results, not only rendered text.
      #expect(try ids(User.email.upper() == "B@EXAMPLE.COM") == [["2"]])
      #expect(try ids(User.age.abs() > 20) == [["1"]])
    }

    @Test("Predicates with column and expression operands evaluate correctly")
    func testOperandPredicates() throws {
      let database = try makeDatabaseWithUsers()
      // Row 3's age equals its id, and sits on the lower bound of [id, LENGTH(email)].
      // swift-format-ignore
      try database.run(
        renderer.render(
          User.insert {
            .id(3)
            .email("c@example.com")
            .age(3)
          }))
      try database.run(
        renderer.render(
          User.update(where: User.id == 1) { .notes("a%") }))
      try database.run(
        renderer.render(
          User.update(where: User.id == 2) { .notes("z%") }))

      func ids(_ predicate: SQLExpression<Bool>) throws -> [[String?]] {
        try database.run(renderer.render(User.schema.select([User.id]).where(predicate)))
      }

      // Ages are 30, 17 and 3; LENGTH(email) is 13 for every row.
      #expect(try ids(User.age.between(User.id, User.email.length())) == [["3"]])
      #expect(try ids(User.age.notBetween(User.id, User.email.length())) == [["1"], ["2"]])
      #expect(try ids(User.age.notBetween(17, 30)) == [["3"]])
      #expect(try ids(User.age.isIn([User.id])) == [["3"]])
      #expect(try ids(User.age.isNotIn([User.id])) == [["1"], ["2"]])
      // Row 3's notes are NULL, so neither LIKE nor NOT LIKE matches it.
      #expect(try ids(User.email.like(User.notes)) == [["1"]])
      #expect(try ids(User.email.notLike(User.notes)) == [["2"]])
    }

    @Test("length() on a blob counts bytes")
    func testBlobLength() throws {
      let database = try SQLiteDatabase()
      let body = Column<Data>(name: "body")
      let files = TableSchema(name: "files", columns: [body])
      try database.run(renderer.renderCreateTable(files))
      try database.run(renderer.render(files.insert { body.set(Data([0, 1, 2])) }))

      #expect(try database.run(renderer.render(files.select([body.length()]))) == [["3"]])
    }

    @Test(
      "Every comparison returns the rows below, on or above its boundary, and never NULL rows",
      arguments: [
        ("==", ["2"]), ("!=", ["1", "3"]), ("<", ["1"]), ("<=", ["1", "2"]), (">", ["3"]),
        (">=", ["2", "3"]),
      ])
    func testComparisons(comparison: String, expected: [String]) throws {
      let database = try makeDatabaseWithSamples()

      // Each shape takes a different overload: an operand with a value, two operands of the same
      // type, and two numeric operands of different types.
      let conditions: [String: [SQLExpression<Bool>]] = [
        "==": [Sample.n == 5, Sample.label == Sample.alt, Sample.x == Sample.m],
        "!=": [Sample.n != 5, Sample.label != Sample.alt, Sample.x != Sample.m],
        "<": [Sample.n < 5, Sample.label < Sample.alt, Sample.x < Sample.m],
        "<=": [Sample.n <= 5, Sample.label <= Sample.alt, Sample.x <= Sample.m],
        ">": [Sample.n > 5, Sample.label > Sample.alt, Sample.x > Sample.m],
        ">=": [Sample.n >= 5, Sample.label >= Sample.alt, Sample.x >= Sample.m],
      ]

      for condition in try #require(conditions[comparison]) {
        let rows = try database.run(
          renderer.render(Sample.schema.select([Sample.id]).where(condition)))
        let sql = try renderer.render(condition)
        #expect(rows == expected.map { [$0] }, "\(sql)")
      }
    }

    @Test("Functions return the values SQLite computes, and aggregates skip NULLs")
    func testFunctionValues() throws {
      let database = try makeDatabaseWithSamples()

      func column(_ item: some Selectable) throws -> [String?] {
        try database.run(renderer.render(Sample.schema.select([item]))).map { $0[0] }
      }
      func value(_ item: some Selectable) throws -> String? {
        try column(item).first ?? nil
      }

      #expect(try value(Sample.n.sum()) == "15")
      #expect(try value(Sample.n.avg()) == "5.0")
      #expect(try value(Sample.n.min()) == "4")
      #expect(try value(Sample.n.max()) == "6")
      #expect(try value(Sample.n.count()) == "3")
      #expect(try value(COUNT(*)) == "5")
      #expect(try column(Sample.delta.abs()) == ["3", "0", "3", nil, nil])
      #expect(try column(Sample.label.lower()) == ["a", "b", "c", nil, nil])
      // The first non-NULL argument wins, in the order the fallbacks were chained.
      #expect(
        try column(Sample.label.coalesce(with: Sample.alt).coalesce(with: "z"))
          == ["A", "B", "C", "z", "B"])
      #expect(
        try column(Sample.label.coalesce(with: "z").coalesce(with: Sample.alt))
          == ["A", "B", "C", "z", "z"])
    }

    @Test("Computed expressions and OR filter rows in a real WHERE")
    func testComputedConditions() throws {
      let database = try makeDatabaseWithSamples()

      func ids(_ predicate: SQLExpression<Bool>) throws -> [[String?]] {
        try database.run(renderer.render(Sample.schema.select([Sample.id]).where(predicate)))
      }

      #expect(try ids(Sample.label.lower() == Sample.alt.lower()) == [["2"]])
      #expect(try ids(Sample.delta.abs() < Sample.n) == [["1"], ["2"], ["3"]])
      #expect(try ids(Sample.delta.abs() > Sample.n.abs()) == [])
      #expect(try ids((Sample.n == 4) || (Sample.label == "C")) == [["1"], ["3"]])
      #expect(try ids(Sample.n.isNotIn([4, 6])) == [["2"]])
      #expect(try ids(Sample.label.notLike("A%")) == [["2"], ["3"]])
    }

    @Test(
      "nil comparisons, <> and IS NOT each return the right rows",
      arguments: [
        // c and d are ('x', 'x'), ('y', 'x'), (NULL, 'x') and (NULL, NULL), with ids 1 to 4.
        ("c == nil", "(\"c\" IS NULL)", ["3", "4"]),
        ("c != nil", "(\"c\" IS NOT NULL)", ["1", "2"]),
        ("c == \"x\"", "(\"c\" = 'x')", ["1"]),
        ("c != \"x\"", "(\"c\" <> 'x')", ["2"]),
        ("c.is(\"x\")", "(\"c\" IS 'x')", ["1"]),
        ("c.isNot(\"x\")", "(\"c\" IS NOT 'x')", ["2", "3", "4"]),
        ("c.is(nil)", "(\"c\" IS NULL)", ["3", "4"]),
        ("c.isNot(nil)", "(\"c\" IS NOT NULL)", ["1", "2"]),
        ("c == missing", "(\"c\" IS NULL)", ["3", "4"]),
        ("c != missing", "(\"c\" IS NOT NULL)", ["1", "2"]),
        ("c == present", "(\"c\" = 'y')", ["2"]),
        ("c != present", "(\"c\" <> 'y')", ["1"]),
        ("c == d", "(\"c\" = \"d\")", ["1"]),
        ("c != d", "(\"c\" <> \"d\")", ["2"]),
        ("c.is(d)", "(\"c\" IS \"d\")", ["1", "4"]),
        ("c.isNot(d)", "(\"c\" IS NOT \"d\")", ["2", "3"]),
      ])
    func testNullComparisons(swift: String, sql: String, expected: [String]) throws {
      let id = Column<Int>(name: "id")
      let c = Column<String?>(name: "c")
      let d = Column<String?>(name: "d")
      let missing: String? = nil
      let present: String? = "y"
      let conditions: [String: SQLExpression<Bool>] = [
        "c == nil": c == nil, "c != nil": c != nil, "c == \"x\"": c == "x", "c != \"x\"": c != "x",
        "c.is(\"x\")": c.is("x"), "c.isNot(\"x\")": c.isNot("x"), "c.is(nil)": c.is(nil),
        "c.isNot(nil)": c.isNot(nil), "c == missing": c == missing, "c != missing": c != missing,
        "c == present": c == present, "c != present": c != present, "c == d": c == d,
        "c != d": c != d, "c.is(d)": c.is(d), "c.isNot(d)": c.isNot(d),
      ]
      let table = TableSchema(name: "t", columns: [id, c, d])
      let rows: [(Int, String?, String?)] = [
        (1, "x", "x"), (2, "y", "x"), (3, nil, "x"), (4, nil, nil),
      ]
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(table))
      try database.run(
        renderer.render(
          table.insert(rows) { row in
            id.set(row.0)
            c.set(row.1)
            d.set(row.2)
          }))

      let condition = try #require(conditions[swift])
      #expect(try renderer.renderInline(condition) == sql)
      #expect(
        try database.run(renderer.render(table.select([id]).where(condition)))
          == expected.map { [$0] })
    }

    @Test("Aggregates of no rows are NULL, and a non-optional fallback replaces it")
    func testEmptyAggregates() throws {
      let database = try makeDatabaseWithSamples()
      try database.run(renderer.render(Sample.delete()))

      func value(_ item: some Selectable) throws -> String? {
        try database.run(renderer.render(Sample.schema.select([item])))[0][0]
      }

      #expect(try value(Sample.id.sum()) == nil)
      #expect(try value(Sample.id.avg()) == nil)
      #expect(try value(Sample.id.min()) == nil)
      #expect(try value(Sample.id.max()) == nil)
      #expect(try value(Sample.id.count()) == "0")
      let total: SQLExpression<Int> = Sample.id.sum().coalesce(with: 0)
      #expect(try value(total) == "0")
    }

    @Test("A non-optional column joins an optional one in either direction")
    func testJoinOptionalForeignKey() throws {
      let database = try makeDatabaseWithUsers()
      try database.run(renderer.renderCreateTable(Tag.schema))
      // swift-format-ignore
      try database.run(
        renderer.render(
          Tag.insert([Tag(ownerId: 2, label: "b"), Tag(ownerId: nil, label: "none")]) {
            tag in
            .ownerId(tag.ownerId)
            .label(tag.label)
          }))

      for condition in [User.id == Tag.ownerId, Tag.ownerId == User.id] {
        let query = User.schema.select([User.id, Tag.label]).join(Tag.self, on: condition)
        #expect(try database.run(renderer.render(query)) == [["2", "b"]])
      }
    }

    @Test("An empty IN list matches nothing")
    func testEmptyInList() throws {
      let database = try makeDatabaseWithUsers()

      let query = User.schema.select().where(User.id.isIn([]))

      #expect(
        try renderer.renderInline(query) == "SELECT * FROM \"users\" WHERE (\"users\".\"id\" IN ())"
      )
      #expect(try database.run(renderer.render(query)).isEmpty)
    }

    @Test("Skipped groups match what SQLite does with an empty IN list")
    func testSkippedGroups() throws {
      let database = try makeDatabaseWithUsers()
      let ids: [Int] = []
      let banned: String? = nil

      func count(@PredicateBuilder _ conditions: () -> PredicateBuilder.Conditions) throws
        -> [[String?]]
      {
        try database.run(
          renderer.render(
            Query {
              SELECT { COUNT(*) }
              FROM(User.self)
              WHERE(conditions)
            }))
      }

      #expect(try count { OR { for id in ids { User.id == id } } } == [["0"]])
      #expect(try count { User.id.isIn(ids) } == [["0"]])
      #expect(try count { NOT { OR { for id in ids { User.id == id } } } } == [["2"]])
      #expect(try count { User.id.isNotIn(ids) } == [["2"]])
      #expect(try count { NOT { if let banned { User.email == banned } } } == [["0"]])
      #expect(try count { if let banned { NOT { User.email == banned } } } == [["2"]])
    }

    @Test("The README's query examples run")
    func testReadmeQueries() throws {
      let database = try makeDatabaseWithUsers()
      try database.run("UPDATE users SET name = 'Ada' WHERE id = 1")
      try database.run("UPDATE users SET notes = 'n', email = 'b@other.org' WHERE id = 2")

      func users(named search: String?, excluding ids: [Int]) -> Query {
        Query {
          SELECT(*)
          FROM(User.self)
          WHERE {
            User.active == true
            if let search { User.name.like(search) }
            for id in ids { User.id != id }
          }
        }
      }

      #expect(try database.run(renderer.render(users(named: nil, excluding: []))).count == 2)
      #expect(try database.run(renderer.render(users(named: "Ad%", excluding: []))).count == 1)
      #expect(try database.run(renderer.render(users(named: nil, excluding: [1, 2]))).isEmpty)

      let grouped = Query {
        SELECT { User.id }
        FROM(User.self)
        WHERE {
          User.active == true
          OR {
            User.notes == nil
            User.email.like("%@example.com")
          }
        }
      }
      #expect(try database.run(renderer.render(grouped)) == [["1"]])
    }

    @Test("Joins with aliases return matching rows")
    func testJoin() throws {
      let database = try makeDatabaseWithUsers()
      try database.run(renderer.renderCreateTable(Post.schema))
      // swift-format-ignore
      try database.run(
        renderer.render(
          Post.insert {
            .id(9)
            .userId(2)
            .title("Hi")
          }))

      let user = User.as("u")
      let post = Post.as("p")
      let aliased = user.select([user.email, post.title]).join(post, on: user.id == post.userId)
      let unaliased = User.schema
        .select([User.email, Post.title])
        .join(Post.self, on: User.id == Post.userId)

      #expect(try database.run(renderer.render(aliased)) == [["b@example.com", "Hi"]])
      #expect(try database.run(renderer.render(unaliased)) == [["b@example.com", "Hi"]])
    }

    @Test("A left join keeps a user without posts, with NULL post columns")
    func testLeftJoin() throws {
      let database = try makeDatabaseWithUsers()
      try database.run(renderer.renderCreateTable(Post.schema))
      // swift-format-ignore
      try database.run(
        renderer.render(
          Post.insert {
            .id(9)
            .userId(2)
            .title("Hi")
          }))

      let user = User.as("u")
      let post = Post.as("p")
      let query = user.select([user.email, post.title]).leftJoin(post, on: user.id == post.userId)

      #expect(
        try renderer.renderInline(query)
          == "SELECT \"u\".\"email\", \"p\".\"title\" FROM \"users\" AS \"u\" LEFT JOIN \"posts\" AS \"p\" ON (\"u\".\"id\" = \"p\".\"user_id\")"
      )
      #expect(
        try database.run(renderer.render(query)) == [
          ["a@example.com", nil], ["b@example.com", "Hi"],
        ])
    }

    @Test("A self-join uses only typed columns, and a left self-join keeps rows without a match")
    func testSelfJoin() throws {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(Employee.schema))
      // swift-format-ignore
      try database.run(
        renderer.render(
          Employee.insert([
            Employee(id: 1, name: "Ada", managerId: nil),
            Employee(id: 2, name: "Bob", managerId: 1),
            Employee(id: 3, name: "Cy", managerId: 1),
          ]) { employee in
            .id(employee.id)
            .name(employee.name)
            .managerId(employee.managerId)
          }))

      let manager = Employee.as("m")
      let query = Query {
        SELECT {
          Employee.name
          manager.name
        }
        FROM(Employee.self)
        JOIN(manager) { Employee.managerId == manager.id }
      }

      #expect(
        try renderer.renderInline(query)
          == "SELECT \"employees\".\"name\", \"m\".\"name\" FROM \"employees\" INNER JOIN \"employees\" AS \"m\" ON (\"employees\".\"manager_id\" = \"m\".\"id\")"
      )
      #expect(try database.run(renderer.render(query)) == [["Bob", "Ada"], ["Cy", "Ada"]])

      let everyone = Query {
        SELECT {
          Employee.name
          manager.name
        }
        FROM(Employee.self)
        LEFT_JOIN(manager) { Employee.managerId == manager.id }
      }
      #expect(
        try database.run(renderer.render(everyone)) == [
          ["Ada", nil], ["Bob", "Ada"], ["Cy", "Ada"],
        ])
    }

    @Test("A column from a table missing from the query fails instead of returning its name")
    func testForgottenJoinFails() throws {
      let database = try makeDatabaseWithUsers()
      try database.run(renderer.renderCreateTable(Post.schema))

      // Unqualified, SQLite would read "title" as the text 'title' for every user.
      #expect(try database.run("SELECT \"title\" FROM \"users\"") == [["title"], ["title"]])
      #expect {
        try database.run(renderer.render(User.schema.select([Post.title])))
      } throws: { error in
        String(describing: error).contains("no such column: posts.title")
      }
    }

    @Test("The query DSL's examples return the expected rows")
    func testQueryDSL() throws {
      let database = try makeDatabaseWithUsers()
      try database.run(renderer.renderCreateTable(Post.schema))
      // swift-format-ignore
      try database.run(
        renderer.render(
          Post.insert([(1, "Swift"), (2, "SQL")]) { post in
            .id(post.0)
            .userId(post.0)
            .title(post.1)
          }))
      try database.run("UPDATE users SET notes = 'n' WHERE id = 1")

      func rows(search: String?, ids: [Int] = []) throws -> [[String?]] {
        let post = Post.as("p")
        return try database.run(
          renderer.render(
            Query {
              SELECT {
                User.id
                User.email.upper()
                post.title
              }
              FROM(User.self)
              JOIN(post) { User.id == post.userId }
              WHERE {
                User.active == true
                if let search { post.title.like(search) }
                for id in ids { User.id != id }
                OR {
                  User.notes == nil
                  User.age > 18
                }
              }
            }))
      }

      #expect(
        try rows(search: nil) == [["1", "A@EXAMPLE.COM", "Swift"], ["2", "B@EXAMPLE.COM", "SQL"]])
      #expect(try rows(search: "S%L") == [["2", "B@EXAMPLE.COM", "SQL"]])
      #expect(try rows(search: nil, ids: [2]) == [["1", "A@EXAMPLE.COM", "Swift"]])

      let filtered = Query {
        SELECT { COUNT(*) }
        FROM(User.self)
        WHERE {
          NOT { User.notes == nil }
        }
      }
      #expect(try database.run(renderer.render(filtered)) == [["1"]])

      let everything = Query {
        SELECT(*)
        FROM(Post.self)
      }
      #expect(
        try database.run(renderer.render(everything)) == [["1", "1", "Swift"], ["2", "2", "SQL"]])
    }

    @Test("ORDER_BY sorts rows, breaks ties with later lines, and puts NULL first ascending")
    func testOrderBy() throws {
      let database = try makeDatabaseWithSamples()

      func ids(@OrderingBuilder _ orderings: () -> [SQLOrdering]) throws -> [String?] {
        try database.run(
          renderer.render(
            Query {
              SELECT { Sample.id }
              FROM(Sample.self)
              ORDER_BY(orderings)
            })
        ).map { $0[0] }
      }

      #expect(try ids { Sample.id.descending() } == ["5", "4", "3", "2", "1"])
      #expect(
        try ids {
          Sample.n.ascending()
          Sample.id.descending()
        } == ["5", "4", "1", "2", "3"])
      #expect(
        try ids {
          Sample.n.descending()
          Sample.id.ascending()
        } == ["3", "2", "1", "4", "5"])
      // The README's way to sort NULL last.
      #expect(
        try ids {
          Sample.n.isNull.ascending()
          Sample.n.ascending()
          Sample.id.ascending()
        } == ["1", "2", "3", "4", "5"])
      // A bound value inside an ordering: the NULLs sort as 5, between 4 and 6.
      #expect(
        try ids {
          Sample.n.coalesce(with: 5).descending()
          Sample.id.ascending()
        } == ["3", "2", "4", "5", "1"])
    }

    @Test("LIMIT and its offset page through sorted rows")
    func testLimit() throws {
      let database = try makeDatabaseWithSamples()

      func ids(_ count: Int, offset: Int? = nil) throws -> [String?] {
        let query = Query {
          SELECT { Sample.id }
          FROM(Sample.self)
          ORDER_BY { Sample.id.descending() }
          LIMIT(count, offset: offset)
        }
        let rows = try database.run(renderer.render(query))
        #expect(try database.run(renderer.renderInline(query)) == rows)
        return rows.map { $0[0] }
      }

      #expect(try ids(2) == ["5", "4"])
      #expect(try ids(2, offset: 0) == ["5", "4"])
      #expect(try ids(2, offset: 2) == ["3", "2"])
      #expect(try ids(2, offset: 4) == ["1"])
      #expect(try ids(2, offset: 6) == [])
      #expect(try ids(0) == [])
    }

    @Test("GROUP_BY makes a row per value, NULL included, and HAVING filters the groups")
    func testGroupBy() throws {
      let database = try makeDatabaseWithSamples()

      func groups(atLeast minimum: Int?) throws -> [[String?]] {
        try database.run(
          renderer.render(
            Query {
              SELECT {
                Sample.alt
                COUNT(*)
                Sample.n.sum()
              }
              FROM(Sample.self)
              GROUP_BY { Sample.alt }
              HAVING { if let minimum { COUNT(*) >= minimum } }
              ORDER_BY { Sample.alt.ascending() }
            }))
      }

      #expect(try groups(atLeast: nil) == [[nil, "1", nil], ["B", "4", "15"]])
      #expect(try groups(atLeast: 2) == [["B", "4", "15"]])

      // WHERE filters rows before grouping, the grouping binds a value, and HAVING reads a sum.
      let byFallback = Query {
        SELECT {
          Sample.label.coalesce(with: "none")
          COUNT(*)
        }
        FROM(Sample.self)
        WHERE { Sample.id > 1 }
        GROUP_BY { Sample.label.coalesce(with: "none") }
        HAVING { Sample.id.sum() > 2 }
        ORDER_BY {
          COUNT(*).descending()
          Sample.id.min().ascending()
        }
        LIMIT(2)
      }
      #expect(try database.run(renderer.render(byFallback)) == [["none", "2"], ["C", "1"]])
    }

    @Test("The README's grouping example counts posts, and keeps users without any")
    func testReadmeGrouping() throws {
      let database = try makeDatabaseWithUsers()
      try database.run(renderer.renderCreateTable(Post.schema))
      // swift-format-ignore
      try database.run(
        renderer.render(
          Post.insert([1, 2]) { id in
            .id(id)
            .userId(1)
            .title("t")
          }))

      let query = Query {
        SELECT {
          User.id
          Post.id.count()
        }
        FROM(User.self)
        LEFT_JOIN(Post.self) { User.id == Post.userId }
        GROUP_BY { User.id }
        ORDER_BY { Post.id.count().descending() }
      }
      #expect(try database.run(renderer.render(query)) == [["1", "2"], ["2", "0"]])
    }

    @Test("SELECT_DISTINCT returns each whole row once, with NULLs equal, before LIMIT counts them")
    func testSelectDistinct() throws {
      let database = try makeDatabaseWithSamples()

      let one = Query {
        SELECT_DISTINCT { Sample.alt }
        FROM(Sample.self)
        ORDER_BY { Sample.alt.ascending() }
        LIMIT(2)
      }
      #expect(try database.run(renderer.render(one)) == [[nil], ["B"]])

      // Samples 4 and 5 have the same NULL label but different alts, so both rows stay.
      let pairs = Query {
        SELECT_DISTINCT {
          Sample.label
          Sample.alt
        }
        FROM(Sample.self)
        WHERE { Sample.label == nil }
        ORDER_BY { Sample.alt.ascending() }
      }
      #expect(try database.run(renderer.render(pairs)) == [[nil, nil], [nil, "B"]])

      let nullLabels = Query {
        SELECT_DISTINCT { Sample.label }
        FROM(Sample.self)
        WHERE { Sample.label == nil }
      }
      #expect(try database.run(renderer.render(nullLabels)) == [[nil]])

      let everything = Query {
        SELECT_DISTINCT(*)
        FROM(Sample.self)
      }
      #expect(try database.run(renderer.render(everything)).count == 5)
    }

    @Test("Arithmetic calculates as its types say, and dividing by a column of 0 is NULL")
    func testArithmetic() throws {
      let database = try makeDatabaseWithSamples()

      // Sample 3: n is 6, m is 5, x is 5.5 and delta is 3. Bound and inline agree.
      func value(_ item: some Selectable, id: Int = 3) throws -> String? {
        let query = Query {
          SELECT { item }
          FROM(Sample.self)
          WHERE { Sample.id == id }
        }
        let bound = try database.run(renderer.render(query))
        #expect(try database.run(renderer.renderInline(query)) == bound)
        return try #require(bound.first)[0]
      }

      #expect(try value(Sample.n + Sample.m * 2) == "16")
      #expect(try value((Sample.n + Sample.m) * 2) == "22")
      #expect(try value(10 - Sample.n - 1) == "3")
      #expect(try value(Sample.n - -1) == "7")
      #expect(try value(Sample.n / 4) == "1")
      #expect(try value(Sample.n.asDouble() / 4) == "1.5")
      #expect(try value(Sample.x * Sample.n.asDouble()) == "33.0")
      #expect(try value(Sample.n % 4) == "2")
      #expect(try value(-7 % Sample.delta) == "-1")
      // Sample 2: delta is 0.
      #expect(try value(Sample.n / Sample.delta, id: 2) == nil)
      #expect(try value(Sample.x / Sample.delta.asDouble(), id: 2) == nil)
      #expect(try value(Sample.n % Sample.delta, id: 2) == nil)
      #expect(try value(Sample.n + 1, id: 4) == nil)
      // An integer too large for 64 bits becomes a REAL, as the README says.
      // SQLite versions print different numbers of digits, so this checks the form.
      #expect(try value(Sample.n + Int.max)?.hasPrefix("9.2233720368547") == true)
    }

    @Test("An update counts up, and an upsert adds to the stored value")
    func testCounter() throws {
      let database = try makeDatabaseWithUsers()

      try database.run(
        renderer.render(User.update(where: User.id == 1) { old in .age(old.age + 1) }))
      #expect(try database.run("SELECT age FROM users ORDER BY id") == [["31"], ["17"]])

      try database.run(
        renderer.render(
          User.insert { .id(2).email("b@example.com").age(5) }
            .onConflictUpdate(columns: .id) { old, excluded in .age(old.age + excluded.age) }))
      #expect(try database.run("SELECT age FROM users ORDER BY id") == [["31"], ["22"]])
    }

    /// Folder 1, and folder 2 with folder 3 inside it.
    private func makeDatabaseWithFolders() throws -> SQLiteDatabase {
      let database = try SQLiteDatabase()
      try database.run("PRAGMA foreign_keys = ON")
      // A table can be created before the one it references.
      try database.run(renderer.renderCreateTable(File.schema))
      try database.run(renderer.renderCreateTable(Folder.schema))
      // swift-format-ignore
      try database.run(
        renderer.render(
          Folder.insert([(1, nil), (2, nil), (3, 2)] as [(Int, Int?)]) { folder in
            .id(folder.0)
            .parent(folder.1)
          }))
      return database
    }

    @Test("A foreign key rejects a missing row, and accepts NULL")
    func testForeignKeyEnforced() throws {
      let database = try makeDatabaseWithFolders()

      try database.run(renderer.render(File.insert { .id(1).folder(nil) }))
      let error = #expect(throws: SQLiteError.self) {
        try database.run(renderer.render(File.insert { .id(2).folder(99) }))
      }
      #expect(error?.description.contains("FOREIGN KEY constraint failed") == true)
    }

    @Test("Foreign key actions cascade, set NULL and set the default")
    func testForeignKeyActions() throws {
      let database = try makeDatabaseWithFolders()
      try database.run(renderer.render(File.insert { .id(1).folder(3).backup(2) }))

      // Folder 3 goes with its parent, so the file loses its folder and gets the default backup.
      try database.run(renderer.render(Folder.delete(where: Folder.id == 2)))
      #expect(try database.run("SELECT id FROM folders") == [["1"]])
      #expect(try database.run("SELECT folder, backup FROM files") == [[nil, "1"]])

      // The default must still exist, so folder 1 can't go while a file needs it.
      #expect(throws: SQLiteError.self) {
        try database.run(renderer.render(Folder.delete(where: Folder.id == 1)))
      }

      try database.run(renderer.render(Folder.insert { .id(4).parent(nil) }))
      try database.run(renderer.render(Folder.insert { .id(5).parent(4) }))
      try database.run(renderer.render(Folder.update(where: Folder.id == 4) { .id(40) }))
      #expect(try database.run("SELECT parent FROM folders WHERE id = 5") == [["40"]])
    }

    @Test("A foreign key column is added to a table with rows only without a default")
    func testAddForeignKeyColumn() throws {
      let database = try makeDatabaseWithFolders()

      let column = Column<Int?>(name: "link").references(Folder.id)
      try database.run(renderer.render(Folder.schema.addColumn(column)))
      #expect(try database.run("SELECT link FROM folders WHERE id = 1") == [[nil]])

      // What `render` throws on, written by hand.
      #expect(throws: SQLiteError.self) {
        try database.run(
          "ALTER TABLE folders ADD COLUMN other INTEGER DEFAULT 1 REFERENCES folders (id)")
      }
    }

    @Test("AUTOINCREMENT doesn't reuse the id of a deleted row, and a plain primary key does")
    func testAutoIncrement() throws {
      let database = try makeDatabaseWithUsers()
      try database.run(renderer.renderCreateTable(Ticket.schema))

      for title in ["a", "b"] {
        try database.run(renderer.render(Ticket.insert { .title(title) }))
      }
      try database.run(renderer.render(Ticket.delete(where: Ticket.id == 2)))
      try database.run(renderer.render(Ticket.insert { .title("c") }))
      #expect(try database.run("SELECT id, title FROM tickets") == [["1", "a"], ["3", "c"]])

      try database.run(renderer.render(User.delete(where: User.id == 2)))
      try database.run(renderer.render(User.insert { .email("c@example.com") }))
      #expect(try database.run("SELECT id FROM users") == [["1"], ["2"]])
    }

    @Test("Hostile text and identifiers are stored as plain data")
    func testQuoting() throws {
      let database = try SQLiteDatabase()
      let hostile = "O'Brien'); DROP TABLE \"we\"\"ird\"; --"
      let schema = TableSchema(name: "we\"ird", columns: [Column<String>(name: "c\"ol")])

      try database.run(renderer.renderCreateTable(schema))
      let column = Column<String>(name: "c\"ol")
      // Bound once, and once written in as a literal, which must escape the quotes.
      let insert = schema.insert { column.set(hostile) }
      try database.run(renderer.render(insert))
      try database.run(renderer.renderInline(insert))

      let query = schema.select([column]).where(column == hostile)

      #expect(try database.run(renderer.render(query)) == [[hostile], [hostile]])
      #expect(try database.run(renderer.renderInline(query)) == [[hostile], [hostile]])
    }

    @Test("Infinity round-trips, and compares above every finite value")
    func testInfinity() throws {
      let database = try SQLiteDatabase()
      let d = Column<Double>(name: "d")
      let schema = TableSchema(name: "n", columns: [d])
      try database.run(renderer.renderCreateTable(schema))
      // Bound once, and once written in as `9e999`, which SQLite reads as infinity.
      let insert = schema.insert([Double.infinity, -.infinity, 1]) { d.set($0) }
      try database.run(renderer.render(insert))
      try database.run(renderer.renderInline(insert))

      #expect(
        try database.run("SELECT d FROM n ORDER BY d")
          == [["-Inf"], ["-Inf"], ["1.0"], ["1.0"], ["Inf"], ["Inf"]])
      let query = schema.select([d]).where(d >= Double.infinity)
      #expect(try database.run(renderer.render(query)) == [["Inf"], ["Inf"]])
      #expect(try database.run(renderer.renderInline(query)) == [["Inf"], ["Inf"]])
    }

    @Test("A column's table matches the table's name case-insensitively, as in SQLite")
    func testTableNameCase() throws {
      let database = try SQLiteDatabase()
      let id = Column<Int>(name: "id", table: "Things")
      let schema = TableSchema(name: "things", columns: [Column<Int>(name: "id")])
      try database.run(renderer.renderCreateTable(schema))

      try database.run(renderer.render(schema.insert { id.set(1) }))
      try database.run(renderer.render(schema.update(where: id == 1) { id.set(id.abs()) }))

      #expect(try database.run("SELECT id FROM things") == [["1"]])
    }

    @Test("Numeric extremes round-trip")
    func testNumericExtremes() throws {
      let database = try SQLiteDatabase()
      let schema = TableSchema(
        name: "n", columns: [Column<Int>(name: "i"), Column<Double>(name: "d")])

      try database.run(renderer.renderCreateTable(schema))
      try database.run(
        renderer.render(
          schema.insert {
            Column<Int>(name: "i").set(Int.min)
            Column<Double>(name: "d").set(1e300)
          }))

      let rows = try database.run("SELECT i, d FROM n")
      #expect(rows == [[String(Int.min), "1.0e+300"]])
    }

    @Schema(name: "notes")
    struct Note {
      @Column(.primaryKey) let id: Int
      @Column let body: String
      @Column let score: Double
      @Column let at: Date
    }

    @Test("Bound text keeps quotes and NUL, and infinity binds as a real")
    func testBoundValuesRoundTrip() throws {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(Note.schema))
      let body = "it's \"quoted\"\0and after NUL"

      // swift-format-ignore
      let insert = try renderer.render(
        Note.insert {
          .id(1)
          .body(body)
          .score(-.infinity)
          .at(Date(timeIntervalSince1970: 0))
        })
      #expect(
        insert.sql == #"INSERT INTO "notes" ("id", "body", "score", "at") VALUES (?, ?, ?, ?)"#)
      try database.run(insert)

      // NUL ends a C string, so read the text back as hex and its length in bytes.
      let expectedHex = Array(body.utf8).map { String(format: "%02X", $0) }.joined()
      #expect(
        try database.run("SELECT hex(body), length(CAST(body AS BLOB)), score FROM notes")
          == [[expectedHex, String(body.utf8.count), "-Inf"]])
      #expect(
        try database.run(renderer.render(Note.schema.select().where(Note.body == body))).count == 1)
    }

    @Test("A bound date compares with one stored inline, and one prepared statement rebinds")
    func testBoundDatesAndReuse() throws {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(Note.schema))
      let early = Date(timeIntervalSince1970: 1_000)
      let late = Date(timeIntervalSince1970: 2_000.5)
      // swift-format-ignore
      try database.run(
        renderer.renderInline(
          Note.insert([(1, early), (2, late)]) { row in
            .id(row.0)
            .body("b")
            .score(0)
            .at(row.1)
          }))

      let between = Date(timeIntervalSince1970: 1_500)
      #expect(
        try database.run(renderer.render(Note.schema.select([Note.id]).where(Note.at > between)))
          == [["2"]])

      // The SQL doesn't change with the values, so one prepared statement serves every id.
      let first = try renderer.render(Note.schema.select([Note.id]).where(Note.id == 1))
      let second = try renderer.render(Note.schema.select([Note.id]).where(Note.id == 2))
      #expect(first.sql == second.sql)
      let prepared = try database.prepare(first.sql)
      defer { sqlite3_finalize(prepared) }
      #expect(try database.step(prepared, binding: first.arguments, sql: first.sql) == [["1"]])
      #expect(try database.step(prepared, binding: second.arguments, sql: second.sql) == [["2"]])
    }

    // `Int` is 32-bit on watchOS's arm64_32, so 64-bit values need `Int64`.
    @Schema(name: "events")
    struct Event {
      @Column(.primaryKey, .autoIncrement) let id: Int64
      @Column(default: 9_223_372_036_854_775_807) let big: Int64
      @Column let at: Int64?
      @Column let n: Int
    }

    @Test("Int64 columns keep Int64.min and .max, bound and inline")
    func testInt64RoundTrip() throws {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(Event.schema))
      try database.run(renderer.render(Event.insert { .id(.min).big(.min).at(.max).n(1) }))
      try database.run(renderer.renderInline(Event.insert { .id(.max).at(.min).n(2) }))

      let min = String(Int64.min)
      let max = String(Int64.max)
      #expect(
        try database.run("SELECT id, big, at, typeof(at) FROM events ORDER BY n")
          == [[min, min, max, "integer"], [max, max, min, "integer"]])
      #expect(
        try database.run(
          renderer.render(Event.schema.select([Event.n]).where(Event.at == Int64.max))) == [["1"]])
      #expect(
        try database.run(
          renderer.renderInline(Event.schema.select([Event.n]).where(Event.id == Int64.min)))
          == [["1"]])
    }

    @Test("An Int64 primary key generates ids, and Int64 calculates and compares with Int")
    func testInt64Expressions() throws {
      let database = try SQLiteDatabase()
      try database.run(renderer.renderCreateTable(Event.schema))
      try database.run(renderer.render(Event.insert { .at(5_000_000_007).n(1) }))
      #expect(try database.run("SELECT id FROM events") == [["1"]])

      func value(_ expression: some SQLOperand) throws -> String? {
        try database.run(renderer.render(Event.schema.select([expression])))[0][0]
      }
      #expect(try value(Event.at % 1_000_000_000) == "7")
      #expect(try value(Event.at.asDouble() / 2) == "2500000003.5")
      #expect(try value(Event.id.asDouble()) == "1.0")
      #expect(try value(Event.id % Event.id) == "0")
      #expect(try value(Event.big - Event.id) == "9223372036854775806")
      #expect(
        try database.run(
          renderer.render(Event.schema.select([Event.n]).where(Event.id == Event.n))) == [["1"]])
    }

    @Schema(name: "messages")
    struct Message {
      @Column(.primaryKey) let id: Int
      @Column(default: "a\0b") let body: String
    }

    @Test("Inline text with NUL keeps it, as a value and as a default")
    func testInlineTextWithNUL() throws {
      let database = try SQLiteDatabase()
      let create = try renderer.renderCreateTable(Message.schema)
      #expect(create.contains(#"DEFAULT (CAST(X'610062' AS TEXT))"#))
      try database.run(create)
      let insert = try renderer.renderInline(Message.insert { .id(1).body("it's\0\0") })
      #expect(insert.contains(#"(CAST(X'697427730000' AS TEXT))"#))
      try database.run(insert)
      try database.run(renderer.renderInline(Message.insert { .id(2) }))
      #expect(
        try database.run("SELECT hex(body), typeof(body) FROM messages ORDER BY id")
          == [["697427730000", "text"], ["610062", "text"]])
      #expect(
        try database.run(
          renderer.renderInline(Message.schema.select([Message.id]).where(Message.body == "a\0b")))
          == [["2"]])
    }
  }
#endif
