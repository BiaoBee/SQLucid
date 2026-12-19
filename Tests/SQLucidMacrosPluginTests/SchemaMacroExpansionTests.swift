#if os(macOS) || os(Linux) || os(Windows)
  import SwiftSyntaxMacrosGenericTestSupport
  import Testing

  @Suite("Macro expansion")
  struct SchemaMacroExpansionTests {
    @Test("Generates columns and a schema with the struct's access level")
    func testGeneratedMembers() {
      expectExpansion(
        """
        @Schema(name: "users", ifNotExists: true)
        public struct User {
            @Column(.primaryKey) public let id: Int
            @Column(name: "display_name", .unique) public let name: String?
            @Column(default: true) public let active: Bool
            @Column public let age: Int?
            let ignored: String
        }
        """,
        expanded: """
          public struct User {
              public let id: Int
              public let name: String?
              public let active: Bool
              public let age: Int?
              let ignored: String

              public nonisolated static let id = Column<Int>(name: "id", table: "users")

              public nonisolated static let name = Column<String?>(name: "display_name", table: "users").unique()

              public nonisolated static let active = Column<Bool>(name: "active", table: "users").default(true)

              public nonisolated static let age = Column<Int?>(name: "age", table: "users")

              public nonisolated static let schema = TableSchema(name: "users", columns: [id, name, active, age], primaryKey: ["id"], ifNotExists: true)

              public nonisolated struct Aliased: SQLTableAlias {
                  public typealias Table = User
                  public let sqlAlias: String
                  public var id: Column<Int> {
                      Column<Int>(name: "id", table: sqlAlias)
                  }
                  public var name: Column<String?> {
                      Column<String?>(name: "display_name", table: sqlAlias)
                  }
                  public var active: Column<Bool> {
                      Column<Bool>(name: "active", table: sqlAlias)
                  }
                  public var age: Column<Int?> {
                      Column<Int?>(name: "age", table: sqlAlias)
                  }
              }

              public nonisolated static func `as`(_ alias: String) -> Aliased {
                  Aliased(sqlAlias: alias)
              }

              public nonisolated struct Values<_Mode>: SQLColumnValues {
                  public var _assignments: [ColumnAssignment] = []
                  public init() {
                  }
                  @available(*, unavailable, message: "'id' is a column of type Int")
                  public static func id<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'id' is a column of type Int")
                  public func id<T>(_ value: T) -> Values {
                      Values()
                  }
                  public static func id(_ value: Int) -> Values {
                      Values().id(value)
                  }
                  public func id(_ value: Int) -> Values {
                      _setting(User.id.set(value))
                  }
                  public static func id(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      Values().id(value)
                  }
                  public func id(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      _setting(User.id.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  public static func id(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  public func id(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "'name' is a column of type String?")
                  public static func name<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'name' is a column of type String?")
                  public func name<T>(_ value: T) -> Values {
                      Values()
                  }
                  public static func name(_ value: String?) -> Values {
                      Values().name(value)
                  }
                  public func name(_ value: String?) -> Values {
                      _setting(User.name.set(value))
                  }
                  public static func name(_ value: some SQLOperand<String?>) -> Values where _Mode == SQLWrite.Update {
                      Values().name(value)
                  }
                  public func name(_ value: some SQLOperand<String?>) -> Values where _Mode == SQLWrite.Update {
                      _setting(User.name.set(value))
                  }
                  public static func name(_ value: some SQLOperand<String>) -> Values where _Mode == SQLWrite.Update {
                      Values().name(value)
                  }
                  public func name(_ value: some SQLOperand<String>) -> Values where _Mode == SQLWrite.Update {
                      _setting(User.name.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  public static func name(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  public func name(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "'active' is a column of type Bool")
                  public static func active<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'active' is a column of type Bool")
                  public func active<T>(_ value: T) -> Values {
                      Values()
                  }
                  public static func active(_ value: Bool) -> Values {
                      Values().active(value)
                  }
                  public func active(_ value: Bool) -> Values {
                      _setting(User.active.set(value))
                  }
                  public static func active(_ value: some SQLOperand<Bool>) -> Values where _Mode == SQLWrite.Update {
                      Values().active(value)
                  }
                  public func active(_ value: some SQLOperand<Bool>) -> Values where _Mode == SQLWrite.Update {
                      _setting(User.active.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  public static func active(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  public func active(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "'age' is a column of type Int?")
                  public static func age<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'age' is a column of type Int?")
                  public func age<T>(_ value: T) -> Values {
                      Values()
                  }
                  public static func age(_ value: Int?) -> Values {
                      Values().age(value)
                  }
                  public func age(_ value: Int?) -> Values {
                      _setting(User.age.set(value))
                  }
                  public static func age(_ value: some SQLOperand<Int?>) -> Values where _Mode == SQLWrite.Update {
                      Values().age(value)
                  }
                  public func age(_ value: some SQLOperand<Int?>) -> Values where _Mode == SQLWrite.Update {
                      _setting(User.age.set(value))
                  }
                  public static func age(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      Values().age(value)
                  }
                  public func age(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      _setting(User.age.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  public static func age(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  public func age(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
              }

              public typealias InsertValues = Values<SQLWrite.Insert>

              public typealias UpdateValues = Values<SQLWrite.Update>

              public nonisolated struct Columns: SQLTableColumns {
                  public let _column: any ColumnRepresentable
                  private init(_ column: any ColumnRepresentable) {
                      _column = column
                  }
                  public static var id: Columns {
                      Columns(User.id)
                  }
                  public static var name: Columns {
                      Columns(User.name)
                  }
                  public static var active: Columns {
                      Columns(User.active)
                  }
                  public static var age: Columns {
                      Columns(User.age)
                  }
              }
          }

          nonisolated extension User: SQLTable, SQLWritableTable {
          }
          """
      )
    }

    @Test("Table name defaults to the lowercased struct name")
    func testDefaultTableName() {
      expectExpansion(
        """
        @Schema
        struct Book {
            @Column let id: Int
        }
        """,
        expanded: """
          struct Book {
              let id: Int

              nonisolated static let id = Column<Int>(name: "id", table: "book")

              nonisolated static let schema = TableSchema(name: "book", columns: [id], primaryKey: [], ifNotExists: false)

              nonisolated struct Aliased: SQLTableAlias {
                  typealias Table = Book
                  let sqlAlias: String
                  var id: Column<Int> {
                      Column<Int>(name: "id", table: sqlAlias)
                  }
              }

              nonisolated static func `as`(_ alias: String) -> Aliased {
                  Aliased(sqlAlias: alias)
              }

              nonisolated struct Values<_Mode>: SQLColumnValues {
                  var _assignments: [ColumnAssignment] = []
                  init() {
                  }
                  @available(*, unavailable, message: "'id' is a column of type Int")
                  static func id<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'id' is a column of type Int")
                  func id<T>(_ value: T) -> Values {
                      Values()
                  }
                  static func id(_ value: Int) -> Values {
                      Values().id(value)
                  }
                  func id(_ value: Int) -> Values {
                      _setting(Book.id.set(value))
                  }
                  static func id(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      Values().id(value)
                  }
                  func id(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      _setting(Book.id.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  static func id(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  func id(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
              }

              typealias InsertValues = Values<SQLWrite.Insert>

              typealias UpdateValues = Values<SQLWrite.Update>

              nonisolated struct Columns: SQLTableColumns {
                  let _column: any ColumnRepresentable
                  private init(_ column: any ColumnRepresentable) {
                      _column = column
                  }
                  static var id: Columns {
                      Columns(Book.id)
                  }
              }
          }

          nonisolated extension Book: SQLTable, SQLWritableTable {
          }
          """
      )
    }

    @Test(
      "Every optional spelling becomes a column of the optional type",
      arguments: ["Int?", "Int!", "Optional<Int>", "Swift.Optional<Int>"]
    )
    func testOptionalSpellings(type: String) {
      expectExpansion(
        """
        @Schema
        struct A {
            @Column var v: \(type)
        }
        """,
        expanded: """
          struct A {
              var v: \(type)

              nonisolated static let v = Column<Int?>(name: "v", table: "a")

              nonisolated static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)

              nonisolated struct Aliased: SQLTableAlias {
                  typealias Table = A
                  let sqlAlias: String
                  var v: Column<Int?> {
                      Column<Int?>(name: "v", table: sqlAlias)
                  }
              }

              nonisolated static func `as`(_ alias: String) -> Aliased {
                  Aliased(sqlAlias: alias)
              }

              nonisolated struct Values<_Mode>: SQLColumnValues {
                  var _assignments: [ColumnAssignment] = []
                  init() {
                  }
                  @available(*, unavailable, message: "'v' is a column of type Int?")
                  static func v<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'v' is a column of type Int?")
                  func v<T>(_ value: T) -> Values {
                      Values()
                  }
                  static func v(_ value: Int?) -> Values {
                      Values().v(value)
                  }
                  func v(_ value: Int?) -> Values {
                      _setting(A.v.set(value))
                  }
                  static func v(_ value: some SQLOperand<Int?>) -> Values where _Mode == SQLWrite.Update {
                      Values().v(value)
                  }
                  func v(_ value: some SQLOperand<Int?>) -> Values where _Mode == SQLWrite.Update {
                      _setting(A.v.set(value))
                  }
                  static func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      Values().v(value)
                  }
                  func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      _setting(A.v.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  static func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
              }

              typealias InsertValues = Values<SQLWrite.Insert>

              typealias UpdateValues = Values<SQLWrite.Update>

              nonisolated struct Columns: SQLTableColumns {
                  let _column: any ColumnRepresentable
                  private init(_ column: any ColumnRepresentable) {
                      _column = column
                  }
                  static var v: Columns {
                      Columns(A.v)
                  }
              }
          }

          nonisolated extension A: SQLTable, SQLWritableTable {
          }
          """
      )
    }

    @Test("A nil default on an optional column generates no default")
    func testNilDefault() {
      expectExpansion(
        """
        @Schema
        struct A {
            @Column(default: nil) let v: String?
        }
        """,
        expanded: """
          struct A {
              let v: String?

              nonisolated static let v = Column<String?>(name: "v", table: "a")

              nonisolated static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)

              nonisolated struct Aliased: SQLTableAlias {
                  typealias Table = A
                  let sqlAlias: String
                  var v: Column<String?> {
                      Column<String?>(name: "v", table: sqlAlias)
                  }
              }

              nonisolated static func `as`(_ alias: String) -> Aliased {
                  Aliased(sqlAlias: alias)
              }

              nonisolated struct Values<_Mode>: SQLColumnValues {
                  var _assignments: [ColumnAssignment] = []
                  init() {
                  }
                  @available(*, unavailable, message: "'v' is a column of type String?")
                  static func v<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'v' is a column of type String?")
                  func v<T>(_ value: T) -> Values {
                      Values()
                  }
                  static func v(_ value: String?) -> Values {
                      Values().v(value)
                  }
                  func v(_ value: String?) -> Values {
                      _setting(A.v.set(value))
                  }
                  static func v(_ value: some SQLOperand<String?>) -> Values where _Mode == SQLWrite.Update {
                      Values().v(value)
                  }
                  func v(_ value: some SQLOperand<String?>) -> Values where _Mode == SQLWrite.Update {
                      _setting(A.v.set(value))
                  }
                  static func v(_ value: some SQLOperand<String>) -> Values where _Mode == SQLWrite.Update {
                      Values().v(value)
                  }
                  func v(_ value: some SQLOperand<String>) -> Values where _Mode == SQLWrite.Update {
                      _setting(A.v.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  static func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
              }

              typealias InsertValues = Values<SQLWrite.Insert>

              typealias UpdateValues = Values<SQLWrite.Update>

              nonisolated struct Columns: SQLTableColumns {
                  let _column: any ColumnRepresentable
                  private init(_ column: any ColumnRepresentable) {
                      _column = column
                  }
                  static var v: Columns {
                      Columns(A.v)
                  }
              }
          }

          nonisolated extension A: SQLTable, SQLWritableTable {
          }
          """
      )
    }

    @Test(".autoIncrement generates a typed column")
    func testAutoIncrement() {
      expectExpansion(
        """
        @Schema
        struct Book {
            @Column(.primaryKey, .autoIncrement) let id: Int
        }
        """,
        expanded: """
          struct Book {
              let id: Int

              nonisolated static let id: Column<Int> = Column<Int>(name: "id", table: "book").autoIncrement()

              nonisolated static let schema = TableSchema(name: "book", columns: [id], primaryKey: ["id"], ifNotExists: false)

              nonisolated struct Aliased: SQLTableAlias {
                  typealias Table = Book
                  let sqlAlias: String
                  var id: Column<Int> {
                      Column<Int>(name: "id", table: sqlAlias)
                  }
              }

              nonisolated static func `as`(_ alias: String) -> Aliased {
                  Aliased(sqlAlias: alias)
              }

              nonisolated struct Values<_Mode>: SQLColumnValues {
                  var _assignments: [ColumnAssignment] = []
                  init() {
                  }
                  @available(*, unavailable, message: "'id' is a column of type Int")
                  static func id<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'id' is a column of type Int")
                  func id<T>(_ value: T) -> Values {
                      Values()
                  }
                  static func id(_ value: Int) -> Values {
                      Values().id(value)
                  }
                  func id(_ value: Int) -> Values {
                      _setting(Book.id.set(value))
                  }
                  static func id(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      Values().id(value)
                  }
                  func id(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      _setting(Book.id.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  static func id(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  func id(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
              }

              typealias InsertValues = Values<SQLWrite.Insert>

              typealias UpdateValues = Values<SQLWrite.Update>

              nonisolated struct Columns: SQLTableColumns {
                  let _column: any ColumnRepresentable
                  private init(_ column: any ColumnRepresentable) {
                      _column = column
                  }
                  static var id: Columns {
                      Columns(Book.id)
                  }
              }
          }

          nonisolated extension Book: SQLTable, SQLWritableTable {
          }
          """
      )
    }

    @Test("references: generates a typed column that references another")
    func testReferences() {
      expectExpansion(
        """
        @Schema
        struct A {
            @Column(references: Outer.B.self, column: "code", onDelete: .setNull, onUpdate: .cascade) let v: String?
        }
        """,
        expanded: """
          struct A {
              let v: String?

              nonisolated static let v: Column<String?> = Column<String?>(name: "v", table: "a").references(Outer.B.code, onDelete: .setNull, onUpdate: .cascade)

              nonisolated static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)

              nonisolated struct Aliased: SQLTableAlias {
                  typealias Table = A
                  let sqlAlias: String
                  var v: Column<String?> {
                      Column<String?>(name: "v", table: sqlAlias)
                  }
              }

              nonisolated static func `as`(_ alias: String) -> Aliased {
                  Aliased(sqlAlias: alias)
              }

              nonisolated struct Values<_Mode>: SQLColumnValues {
                  var _assignments: [ColumnAssignment] = []
                  init() {
                  }
                  @available(*, unavailable, message: "'v' is a column of type String?")
                  static func v<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'v' is a column of type String?")
                  func v<T>(_ value: T) -> Values {
                      Values()
                  }
                  static func v(_ value: String?) -> Values {
                      Values().v(value)
                  }
                  func v(_ value: String?) -> Values {
                      _setting(A.v.set(value))
                  }
                  static func v(_ value: some SQLOperand<String?>) -> Values where _Mode == SQLWrite.Update {
                      Values().v(value)
                  }
                  func v(_ value: some SQLOperand<String?>) -> Values where _Mode == SQLWrite.Update {
                      _setting(A.v.set(value))
                  }
                  static func v(_ value: some SQLOperand<String>) -> Values where _Mode == SQLWrite.Update {
                      Values().v(value)
                  }
                  func v(_ value: some SQLOperand<String>) -> Values where _Mode == SQLWrite.Update {
                      _setting(A.v.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  static func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
              }

              typealias InsertValues = Values<SQLWrite.Insert>

              typealias UpdateValues = Values<SQLWrite.Update>

              nonisolated struct Columns: SQLTableColumns {
                  let _column: any ColumnRepresentable
                  private init(_ column: any ColumnRepresentable) {
                      _column = column
                  }
                  static var v: Columns {
                      Columns(A.v)
                  }
              }
          }

          nonisolated extension A: SQLTable, SQLWritableTable {
          }
          """
      )
    }

    @Test("A backticked property maps to an unescaped column name")
    func testBacktickedProperty() {
      expectExpansion(
        """
        @Schema
        struct A {
            @Column let `order`: Int
        }
        """,
        expanded: """
          struct A {
              let `order`: Int

              nonisolated static let `order` = Column<Int>(name: "order", table: "a")

              nonisolated static let schema = TableSchema(name: "a", columns: [`order`], primaryKey: [], ifNotExists: false)

              nonisolated struct Aliased: SQLTableAlias {
                  typealias Table = A
                  let sqlAlias: String
                  var `order`: Column<Int> {
                      Column<Int>(name: "order", table: sqlAlias)
                  }
              }

              nonisolated static func `as`(_ alias: String) -> Aliased {
                  Aliased(sqlAlias: alias)
              }

              nonisolated struct Values<_Mode>: SQLColumnValues {
                  var _assignments: [ColumnAssignment] = []
                  init() {
                  }
                  @available(*, unavailable, message: "'order' is a column of type Int")
                  static func `order`<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'order' is a column of type Int")
                  func `order`<T>(_ value: T) -> Values {
                      Values()
                  }
                  static func `order`(_ value: Int) -> Values {
                      Values().`order`(value)
                  }
                  func `order`(_ value: Int) -> Values {
                      _setting(A.`order`.set(value))
                  }
                  static func `order`(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      Values().`order`(value)
                  }
                  func `order`(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      _setting(A.`order`.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  static func `order`(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  func `order`(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
              }

              typealias InsertValues = Values<SQLWrite.Insert>

              typealias UpdateValues = Values<SQLWrite.Update>

              nonisolated struct Columns: SQLTableColumns {
                  let _column: any ColumnRepresentable
                  private init(_ column: any ColumnRepresentable) {
                      _column = column
                  }
                  static var `order`: Columns {
                      Columns(A.`order`)
                  }
              }
          }

          nonisolated extension A: SQLTable, SQLWritableTable {
          }
          """
      )
    }

    @Test("Composite primary keys use column names")
    func testCompositePrimaryKey() {
      expectExpansion(
        """
        @Schema(primaryKey: ["user_id", "role"])
        struct Membership {
            @Column(name: "user_id") let userId: Int
            @Column let role: String
        }
        """,
        expanded: """
          struct Membership {
              let userId: Int
              let role: String

              nonisolated static let userId = Column<Int>(name: "user_id", table: "membership")

              nonisolated static let role = Column<String>(name: "role", table: "membership")

              nonisolated static let schema = TableSchema(name: "membership", columns: [userId, role], primaryKey: ["user_id", "role"], ifNotExists: false)

              nonisolated struct Aliased: SQLTableAlias {
                  typealias Table = Membership
                  let sqlAlias: String
                  var userId: Column<Int> {
                      Column<Int>(name: "user_id", table: sqlAlias)
                  }
                  var role: Column<String> {
                      Column<String>(name: "role", table: sqlAlias)
                  }
              }

              nonisolated static func `as`(_ alias: String) -> Aliased {
                  Aliased(sqlAlias: alias)
              }

              nonisolated struct Values<_Mode>: SQLColumnValues {
                  var _assignments: [ColumnAssignment] = []
                  init() {
                  }
                  @available(*, unavailable, message: "'userId' is a column of type Int")
                  static func userId<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'userId' is a column of type Int")
                  func userId<T>(_ value: T) -> Values {
                      Values()
                  }
                  static func userId(_ value: Int) -> Values {
                      Values().userId(value)
                  }
                  func userId(_ value: Int) -> Values {
                      _setting(Membership.userId.set(value))
                  }
                  static func userId(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      Values().userId(value)
                  }
                  func userId(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      _setting(Membership.userId.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  static func userId(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  func userId(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "'role' is a column of type String")
                  static func role<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'role' is a column of type String")
                  func role<T>(_ value: T) -> Values {
                      Values()
                  }
                  static func role(_ value: String) -> Values {
                      Values().role(value)
                  }
                  func role(_ value: String) -> Values {
                      _setting(Membership.role.set(value))
                  }
                  static func role(_ value: some SQLOperand<String>) -> Values where _Mode == SQLWrite.Update {
                      Values().role(value)
                  }
                  func role(_ value: some SQLOperand<String>) -> Values where _Mode == SQLWrite.Update {
                      _setting(Membership.role.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  static func role(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  func role(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
              }

              typealias InsertValues = Values<SQLWrite.Insert>

              typealias UpdateValues = Values<SQLWrite.Update>

              nonisolated struct Columns: SQLTableColumns {
                  let _column: any ColumnRepresentable
                  private init(_ column: any ColumnRepresentable) {
                      _column = column
                  }
                  static var userId: Columns {
                      Columns(Membership.userId)
                  }
                  static var role: Columns {
                      Columns(Membership.role)
                  }
              }
          }

          nonisolated extension Membership: SQLTable, SQLWritableTable {
          }
          """
      )
    }

    @Test("Observers keep a property stored; other members are ignored")
    func testObserversAndIgnoredMembers() {
      expectExpansion(
        """
        @Schema
        struct A {
            @Column var v: Int {
                didSet {
                }
            }
            let helper = 1
            nonisolated static let shared = 2
            var computed: Int {
                1
            }
            func method() {
            }
        }
        """,
        expanded: """
          struct A {
              var v: Int {
                  didSet {
                  }
              }
              let helper = 1
              nonisolated static let shared = 2
              var computed: Int {
                  1
              }
              func method() {
              }

              nonisolated static let v = Column<Int>(name: "v", table: "a")

              nonisolated static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)

              nonisolated struct Aliased: SQLTableAlias {
                  typealias Table = A
                  let sqlAlias: String
                  var v: Column<Int> {
                      Column<Int>(name: "v", table: sqlAlias)
                  }
              }

              nonisolated static func `as`(_ alias: String) -> Aliased {
                  Aliased(sqlAlias: alias)
              }

              nonisolated struct Values<_Mode>: SQLColumnValues {
                  var _assignments: [ColumnAssignment] = []
                  init() {
                  }
                  @available(*, unavailable, message: "'v' is a column of type Int")
                  static func v<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'v' is a column of type Int")
                  func v<T>(_ value: T) -> Values {
                      Values()
                  }
                  static func v(_ value: Int) -> Values {
                      Values().v(value)
                  }
                  func v(_ value: Int) -> Values {
                      _setting(A.v.set(value))
                  }
                  static func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      Values().v(value)
                  }
                  func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      _setting(A.v.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  static func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
              }

              typealias InsertValues = Values<SQLWrite.Insert>

              typealias UpdateValues = Values<SQLWrite.Update>

              nonisolated struct Columns: SQLTableColumns {
                  let _column: any ColumnRepresentable
                  private init(_ column: any ColumnRepresentable) {
                      _column = column
                  }
                  static var v: Columns {
                      Columns(A.v)
                  }
              }
          }

          nonisolated extension A: SQLTable, SQLWritableTable {
          }
          """
      )
    }

    @Test("The macro leaves .nullable to the compiler, which reports it as unavailable")
    func testNullableFlagIsLeftToTheCompiler() {
      expectExpansion(
        """
        @Schema
        struct A {
            @Column(.nullable) let v: Int
        }
        """,
        expanded: """
          struct A {
              let v: Int

              nonisolated static let v = Column<Int>(name: "v", table: "a")

              nonisolated static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)

              nonisolated struct Aliased: SQLTableAlias {
                  typealias Table = A
                  let sqlAlias: String
                  var v: Column<Int> {
                      Column<Int>(name: "v", table: sqlAlias)
                  }
              }

              nonisolated static func `as`(_ alias: String) -> Aliased {
                  Aliased(sqlAlias: alias)
              }

              nonisolated struct Values<_Mode>: SQLColumnValues {
                  var _assignments: [ColumnAssignment] = []
                  init() {
                  }
                  @available(*, unavailable, message: "'v' is a column of type Int")
                  static func v<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'v' is a column of type Int")
                  func v<T>(_ value: T) -> Values {
                      Values()
                  }
                  static func v(_ value: Int) -> Values {
                      Values().v(value)
                  }
                  func v(_ value: Int) -> Values {
                      _setting(A.v.set(value))
                  }
                  static func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      Values().v(value)
                  }
                  func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      _setting(A.v.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  static func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
              }

              typealias InsertValues = Values<SQLWrite.Insert>

              typealias UpdateValues = Values<SQLWrite.Update>

              nonisolated struct Columns: SQLTableColumns {
                  let _column: any ColumnRepresentable
                  private init(_ column: any ColumnRepresentable) {
                      _column = column
                  }
                  static var v: Columns {
                      Columns(A.v)
                  }
              }
          }

          nonisolated extension A: SQLTable, SQLWritableTable {
          }
          """
      )
    }

    @Test("A private struct gets fileprivate members, so its extension can see them")
    func testPrivateStruct() {
      expectExpansion(
        """
        @Schema
        private struct A {
            @Column let v: Int
        }
        """,
        expanded: """
          private struct A {
              let v: Int

              fileprivate nonisolated static let v = Column<Int>(name: "v", table: "a")

              fileprivate nonisolated static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)

              fileprivate nonisolated struct Aliased: SQLTableAlias {
                  fileprivate typealias Table = A
                  fileprivate let sqlAlias: String
                  fileprivate var v: Column<Int> {
                      Column<Int>(name: "v", table: sqlAlias)
                  }
              }

              fileprivate nonisolated static func `as`(_ alias: String) -> Aliased {
                  Aliased(sqlAlias: alias)
              }

              fileprivate nonisolated struct Values<_Mode>: SQLColumnValues {
                  fileprivate var _assignments: [ColumnAssignment] = []
                  fileprivate init() {
                  }
                  @available(*, unavailable, message: "'v' is a column of type Int")
                  fileprivate static func v<T>(_ value: T) -> Values {
                      Values()
                  }
                  @available(*, unavailable, message: "'v' is a column of type Int")
                  fileprivate func v<T>(_ value: T) -> Values {
                      Values()
                  }
                  fileprivate static func v(_ value: Int) -> Values {
                      Values().v(value)
                  }
                  fileprivate func v(_ value: Int) -> Values {
                      _setting(A.v.set(value))
                  }
                  fileprivate static func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      Values().v(value)
                  }
                  fileprivate func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                      _setting(A.v.set(value))
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  fileprivate static func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
                  @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                  fileprivate func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                      Values()
                  }
              }

              fileprivate typealias InsertValues = Values<SQLWrite.Insert>

              fileprivate typealias UpdateValues = Values<SQLWrite.Update>

              fileprivate nonisolated struct Columns: SQLTableColumns {
                  fileprivate let _column: any ColumnRepresentable
                  private init(_ column: any ColumnRepresentable) {
                      _column = column
                  }
                  fileprivate static var v: Columns {
                      Columns(A.v)
                  }
              }
          }

          nonisolated extension A: SQLTable, SQLWritableTable {
          }
          """
      )
    }

    @Test("Invalid input produces exactly one error at the right place", arguments: invalidCases)
    func testInvalidInput(_ testCase: InvalidMacroCase) {
      expectExpansion(
        testCase.source,
        expanded: testCase.expanded,
        diagnostics: [
          DiagnosticSpec(message: testCase.message, line: testCase.line, column: testCase.column)
        ]
      )
    }
  }

  private let columnInsideIfMessage =
    "@Column can't be inside #if, since @Schema can't tell which branch is compiled and would leave the column out of the table: move it out of the #if"

  private let fixedDateMessage =
    "default for Date must be a fixed date, such as Date(timeIntervalSince1970: 0): for the current time, set the column in each insert"

  /// Builds a case whose struct has a single member, for errors raised by `@Schema`, which then
  /// generates nothing.
  private func schemaError(
    _ name: String,
    schema: String = "@Schema",
    member: String,
    expandedMember: String,
    message: String,
    line: Int = 3,
    column: Int
  ) -> InvalidMacroCase {
    InvalidMacroCase(
      name: name,
      source: """
        \(schema)
        struct A {
            \(member)
        }
        """,
      expanded: """
        struct A {
            \(expandedMember)
        }
        """,
      message: message,
      line: line,
      column: column
    )
  }

  private let invalidCases: [InvalidMacroCase] = [
    // Targets
    InvalidMacroCase(
      name: "@Schema on a class",
      source: """
        @Schema
        class A {
        }
        """,
      expanded: """
        class A {
        }
        """,
      message: "@Schema can only be attached to a struct",
      line: 1,
      column: 1
    ),
    InvalidMacroCase(
      name: "@Schema on an enum",
      source: """
        @Schema
        enum A {
        }
        """,
      expanded: """
        enum A {
        }
        """,
      message: "@Schema can only be attached to a struct",
      line: 1,
      column: 1
    ),
    schemaError(
      "@Schema without columns",
      member: "let v: Int",
      expandedMember: "let v: Int",
      message: "@Schema requires at least one property annotated with @Column",
      line: 1,
      column: 1
    ),

    // @Schema arguments
    schemaError(
      "non-literal table name",
      schema: "@Schema(name: tableName)",
      member: "@Column let v: Int",
      expandedMember: "let v: Int",
      message: "@Schema name must be a string literal",
      line: 1,
      column: 15
    ),
    schemaError(
      "interpolated table name",
      schema: #"@Schema(name: "a\(1)")"#,
      member: "@Column let v: Int",
      expandedMember: "let v: Int",
      message: "@Schema name must be a string literal",
      line: 1,
      column: 15
    ),
    schemaError(
      "non-literal primary key list",
      schema: "@Schema(primaryKey: keys)",
      member: "@Column let v: Int",
      expandedMember: "let v: Int",
      message: "@Schema primaryKey must be an array literal",
      line: 1,
      column: 21
    ),
    schemaError(
      "non-literal primary key element",
      schema: "@Schema(primaryKey: [key])",
      member: "@Column let v: Int",
      expandedMember: "let v: Int",
      message: "@Schema primaryKey elements must be string literals",
      line: 1,
      column: 22
    ),
    schemaError(
      "non-literal ifNotExists",
      schema: "@Schema(ifNotExists: flag)",
      member: "@Column let v: Int",
      expandedMember: "let v: Int",
      message: "@Schema ifNotExists must be a boolean literal",
      line: 1,
      column: 22
    ),
    schemaError(
      "unknown primary key column",
      schema: #"@Schema(primaryKey: ["nope"])"#,
      member: "@Column let v: Int",
      expandedMember: "let v: Int",
      message: "primaryKey 'nope' is not a column of this schema (columns: v)",
      line: 1,
      column: 1
    ),
    schemaError(
      "primary key naming a property instead of its column",
      schema: #"@Schema(primaryKey: ["userId"])"#,
      member: #"@Column(name: "user_id") let userId: Int"#,
      expandedMember: "let userId: Int",
      message: "primaryKey 'userId' is not a column of this schema (columns: user_id)",
      line: 1,
      column: 1
    ),
    schemaError(
      "duplicate primary key column",
      schema: #"@Schema(primaryKey: ["v", "v"])"#,
      member: "@Column let v: Int",
      expandedMember: "let v: Int",
      message: "primaryKey lists 'v' more than once",
      line: 1,
      column: 1
    ),
    schemaError(
      "@Schema(primaryKey:) combined with .primaryKey",
      schema: #"@Schema(primaryKey: ["v"])"#,
      member: "@Column(.primaryKey) let v: Int",
      expandedMember: "let v: Int",
      message: "use either @Schema(primaryKey:) or @Column(.primaryKey), not both",
      column: 5
    ),
    schemaError(
      "optional column in @Schema(primaryKey:)",
      schema: #"@Schema(primaryKey: ["v"])"#,
      member: "@Column let v: Int?",
      expandedMember: "let v: Int?",
      message: "primaryKey column 'v' cannot be optional: use a non-optional type such as 'Int'",
      column: 5
    ),

    // @Column arguments
    schemaError(
      "table name with NUL",
      schema: #"@Schema(name: "a\0b")"#,
      member: "@Column let v: Int",
      expandedMember: "let v: Int",
      message: "a name can't contain NUL, since SQLite would read the SQL only up to it",
      line: 1,
      column: 15
    ),
    schemaError(
      "column name with NUL",
      member: #"@Column(name: "a\u{0}b") let v: Int"#,
      expandedMember: "let v: Int",
      message: "a name can't contain NUL, since SQLite would read the SQL only up to it",
      column: 19
    ),
    schemaError(
      "non-literal column name",
      member: "@Column(name: columnName) let v: Int",
      expandedMember: "let v: Int",
      message: "@Column name must be a string literal",
      column: 19
    ),
    schemaError(
      "interpolated column name",
      member: #"@Column(name: "a\(1)b") let v: Int"#,
      expandedMember: "let v: Int",
      message: "@Column name must be a string literal",
      column: 19
    ),
    schemaError(
      "flag passed through a variable",
      member: "@Column(flag) let v: Int",
      expandedMember: "let v: Int",
      message: "@Column flags must be written directly: .primaryKey, .unique or .autoIncrement",
      column: 13
    ),
    schemaError(
      "optional primary key",
      member: "@Column(.primaryKey) let v: Int?",
      expandedMember: "let v: Int?",
      message: "a primary key cannot be optional: use a non-optional type such as 'Int'",
      column: 33
    ),
    InvalidMacroCase(
      name: "duplicate column name",
      source: """
        @Schema
        struct A {
            @Column(name: "a") let v: Int
            @Column(name: "a") let w: Int
        }
        """,
      expanded: """
        struct A {
            let v: Int
            let w: Int
        }
        """,
      message: "duplicate column name 'a'",
      line: 4,
      column: 5
    ),
    InvalidMacroCase(
      name: "column names that differ only in case",
      source: """
        @Schema
        struct A {
            @Column let id: Int
            @Column let ID: Int
        }
        """,
      expanded: """
        struct A {
            let id: Int
            let ID: Int
        }
        """,
      message: "column 'ID' has the same name as 'id', since SQLite ignores the case of names",
      line: 4,
      column: 5
    ),
    InvalidMacroCase(
      name: "column name that differs from a property only in case",
      source: """
        @Schema
        struct A {
            @Column(name: "Title") let heading: String
            @Column let title: String
        }
        """,
      expanded: """
        struct A {
            let heading: String
            let title: String
        }
        """,
      message:
        "column 'title' has the same name as 'Title', since SQLite ignores the case of names",
      line: 4,
      column: 5
    ),
    InvalidMacroCase(
      name: "column inside #if",
      source: """
        @Schema
        struct A {
            @Column let id: Int
            #if DEBUG
            @Column let debug: Int
            #endif
        }
        """,
      expanded: """
        struct A {
            let id: Int
            #if DEBUG
            let debug: Int
            #endif
        }
        """,
      message: columnInsideIfMessage,
      line: 5,
      column: 5
    ),
    InvalidMacroCase(
      name: "column inside #else of a nested #if",
      source: """
        @Schema
        struct A {
            @Column let id: Int
            #if os(iOS)
            let other: Int
            #else
            #if DEBUG
            let more: Int
            #else
            @Column let debug: Int
            #endif
            #endif
        }
        """,
      expanded: """
        struct A {
            let id: Int
            #if os(iOS)
            let other: Int
            #else
            #if DEBUG
            let more: Int
            #else
            let debug: Int
            #endif
            #endif
        }
        """,
      message: columnInsideIfMessage,
      line: 10,
      column: 5
    ),

    // Types
    schemaError(
      "array type",
      member: "@Column let v: [Int]",
      expandedMember: "let v: [Int]",
      message:
        "@Column does not support type '[Int]': column types must conform to SQLRepresentable",
      column: 20
    ),
    schemaError(
      "dictionary type",
      member: "@Column let v: [String: Int]",
      expandedMember: "let v: [String: Int]",
      message:
        "@Column does not support type '[String: Int]': column types must conform to SQLRepresentable",
      column: 20
    ),
    schemaError(
      "optional array type",
      member: "@Column let v: [Int]?",
      expandedMember: "let v: [Int]?",
      message:
        "@Column does not support type '[Int]': column types must conform to SQLRepresentable",
      column: 20
    ),
    schemaError(
      "tuple type",
      member: "@Column let v: (Int, Int)",
      expandedMember: "let v: (Int, Int)",
      message:
        "@Column does not support type '(Int, Int)': column types must conform to SQLRepresentable",
      column: 20
    ),
    schemaError(
      "nested optional",
      member: "@Column let v: Int??",
      expandedMember: "let v: Int??",
      message: "@Column does not support nested optional types",
      column: 20
    ),
    schemaError(
      "nested optional spelled with Swift.Optional",
      member: "@Column let v: Swift.Optional<Swift.Optional<Int>>",
      expandedMember: "let v: Swift.Optional<Swift.Optional<Int>>",
      message: "@Column does not support nested optional types",
      column: 20
    ),
    schemaError(
      "column without a type annotation",
      member: "@Column var v = 1",
      expandedMember: "var v = 1",
      message: "@Column properties must declare a type",
      column: 17
    ),
    schemaError(
      "column named schema",
      member: "@Column let schema: Int",
      expandedMember: "let schema: Int",
      message:
        "a @Column property cannot be named 'schema': @Schema generates a member with that name",
      column: 5
    ),

    schemaError(
      "column named as",
      member: "@Column let `as`: Int",
      expandedMember: "let `as`: Int",
      message: "a @Column property cannot be named 'as': @Schema generates a member with that name",
      column: 5
    ),
    schemaError(
      "column named sqlAlias",
      member: "@Column let sqlAlias: String",
      expandedMember: "let sqlAlias: String",
      message:
        "a @Column property cannot be named 'sqlAlias': @Schema generates a member with that name",
      column: 5
    ),
    schemaError(
      "column named _assignments",
      member: "@Column let _assignments: String",
      expandedMember: "let _assignments: String",
      message:
        "a @Column property cannot be named '_assignments': @Schema generates a member with that name",
      column: 5
    ),
    schemaError(
      "column named _setting",
      member: "@Column let _setting: String",
      expandedMember: "let _setting: String",
      message:
        "a @Column property cannot be named '_setting': @Schema generates a member with that name",
      column: 5
    ),
    schemaError(
      "column named Values",
      member: "@Column let Values: Int",
      expandedMember: "let Values: Int",
      message:
        "a @Column property cannot be named 'Values': @Schema generates a member with that name",
      column: 5
    ),
    schemaError(
      "column named Aliased",
      member: "@Column let Aliased: Int",
      expandedMember: "let Aliased: Int",
      message:
        "a @Column property cannot be named 'Aliased': @Schema generates a member with that name",
      column: 5
    ),
    schemaError(
      "column named Columns",
      member: "@Column let Columns: Int",
      expandedMember: "let Columns: Int",
      message:
        "a @Column property cannot be named 'Columns': @Schema generates a member with that name",
      column: 5
    ),
    schemaError(
      "column named InsertValues",
      member: "@Column let InsertValues: Int",
      expandedMember: "let InsertValues: Int",
      message:
        "a @Column property cannot be named 'InsertValues': @Schema generates a member with that name",
      column: 5
    ),
    schemaError(
      "column named like its struct",
      member: "@Column let A: Int",
      expandedMember: "let A: Int",
      message: "a @Column property cannot have its struct's name, 'A': rename one of them",
      column: 5
    ),
    schemaError(
      "nested type named Values",
      member: "@Column let v: Int; struct Values {}",
      expandedMember: "let v: Int; struct Values {}",
      message: "@Schema generates a nested type named 'Values': rename this one",
      column: 32
    ),
    schemaError(
      "nested enum named Columns",
      member: "@Column let v: Int; enum Columns {}",
      expandedMember: "let v: Int; enum Columns {}",
      message: "@Schema generates a nested type named 'Columns': rename this one",
      column: 30
    ),
    schemaError(
      "nested struct named UpdateValues",
      member: "@Column let v: Int; struct UpdateValues {}",
      expandedMember: "let v: Int; struct UpdateValues {}",
      message: "@Schema generates a nested type named 'UpdateValues': rename this one",
      column: 32
    ),
    schemaError(
      "nested typealias named Aliased",
      member: "@Column let v: Int; typealias Aliased = Int",
      expandedMember: "let v: Int; typealias Aliased = Int",
      message: "@Schema generates a nested type named 'Aliased': rename this one",
      column: 35
    ),
    schemaError(
      "column of a type named Values",
      member: "@Column let v: [Values]",
      expandedMember: "let v: [Values]",
      message:
        "inside a @Schema struct, 'Values' means the type @Schema generates: qualify this one with its module, such as 'MyModule.Values', or rename it",
      column: 20
    ),
    schemaError(
      "column of a type named Columns",
      member: "@Column let v: Columns?",
      expandedMember: "let v: Columns?",
      message:
        "inside a @Schema struct, 'Columns' means the type @Schema generates: qualify this one with its module, such as 'MyModule.Columns', or rename it",
      column: 20
    ),
    InvalidMacroCase(
      name: "private struct nested in another type",
      source: """
        enum Outer {
            @Schema
            private struct A {
                @Column let v: Int
            }
        }
        """,
      expanded: """
        enum Outer {
            private struct A {
                let v: Int
            }
        }
        """,
      message:
        "@Schema can't be used on a private struct nested in another type: make it fileprivate",
      line: 2,
      column: 5
    ),

    // Autoincrement
    schemaError(
      "autoIncrement without primaryKey",
      member: "@Column(.autoIncrement) let v: Int",
      expandedMember: "let v: Int",
      message:
        ".autoIncrement needs the table's only primary key: @Column(.primaryKey, .autoIncrement)",
      column: 5
    ),
    InvalidMacroCase(
      name: "autoIncrement in a composite primary key",
      source: """
        @Schema
        struct A {
            @Column(.primaryKey, .autoIncrement) let v: Int
            @Column(.primaryKey) let w: Int
        }
        """,
      expanded: """
        struct A {
            let v: Int
            let w: Int
        }
        """,
      message:
        ".autoIncrement needs the table's only primary key: @Column(.primaryKey, .autoIncrement)",
      line: 3,
      column: 5
    ),

    // Foreign keys
    schemaError(
      "references that is not a type",
      member: #"@Column(references: b) let v: Int"#,
      expandedMember: "let v: Int",
      message: "@Column references must name a table's type, such as User.self",
      column: 25
    ),
    schemaError(
      "column that is not a property name",
      member: #"@Column(references: B.self, column: "a b") let v: Int"#,
      expandedMember: "let v: Int",
      message:
        #"@Column column must be the name of a property of the referenced table, such as "id""#,
      column: 41
    ),
    schemaError(
      "onDelete from a constant",
      member: #"@Column(references: B.self, onDelete: action) let v: Int"#,
      expandedMember: "let v: Int",
      message: "@Column onDelete must be written directly, such as .cascade",
      column: 43
    ),
    schemaError(
      "onUpdate with an unknown action",
      member: #"@Column(references: B.self, onUpdate: .none) let v: Int"#,
      expandedMember: "let v: Int",
      message: "@Column onUpdate must be written directly, such as .cascade",
      column: 43
    ),
    schemaError(
      "onDelete without references",
      member: #"@Column(onDelete: .cascade) let v: Int"#,
      expandedMember: "let v: Int",
      message: "column:, onDelete: and onUpdate: need references:",
      column: 5
    ),
    schemaError(
      "column without references",
      member: #"@Column(column: "id") let v: Int"#,
      expandedMember: "let v: Int",
      message: "column:, onDelete: and onUpdate: need references:",
      column: 5
    ),
    schemaError(
      "setNull on a non-optional",
      member: #"@Column(references: B.self, onDelete: .setNull) let v: Int"#,
      expandedMember: "let v: Int",
      message: "onDelete: .setNull needs an optional property",
      column: 5
    ),
    schemaError(
      "setDefault without a default",
      member: #"@Column(references: B.self, onUpdate: .setDefault) let v: Int"#,
      expandedMember: "let v: Int",
      message: "onUpdate: .setDefault needs a default: or an optional property",
      column: 5
    ),

    // Defaults
    schemaError(
      "nil default on a non-optional",
      member: "@Column(default: nil) let v: Int",
      expandedMember: "let v: Int",
      message: "default nil is only valid for optional properties",
      column: 5
    ),
    schemaError(
      "wrong default for String",
      member: "@Column(default: 1) let v: String",
      expandedMember: "let v: String",
      message: "default for String must be a string literal",
      column: 5
    ),
    schemaError(
      "wrong default for Bool",
      member: "@Column(default: 1) let v: Bool",
      expandedMember: "let v: Bool",
      message: "default for Bool must be true or false",
      column: 5
    ),
    schemaError(
      "wrong default for Int",
      member: #"@Column(default: "x") let v: Int"#,
      expandedMember: "let v: Int",
      message: "default for Int must be an integer literal",
      column: 5
    ),
    schemaError(
      "wrong default for Int64",
      member: #"@Column(default: "x") let v: Int64"#,
      expandedMember: "let v: Int64",
      message: "default for Int64 must be an integer literal",
      column: 5
    ),
    schemaError(
      "default for Int that isn't a single literal",
      member: "@Column(default: 1 + 2) let v: Int",
      expandedMember: "let v: Int",
      message: "default for Int must be an integer literal",
      column: 5
    ),
    schemaError(
      "default for Double that isn't a single literal",
      member: "@Column(default: -(1.5)) let v: Double",
      expandedMember: "let v: Double",
      message: "default for Double must be a numeric literal",
      column: 5
    ),
    schemaError(
      "wrong default for Double",
      member: #"@Column(default: "x") let v: Double"#,
      expandedMember: "let v: Double",
      message: "default for Double must be a numeric literal",
      column: 5
    ),
    schemaError(
      "Date() default",
      member: "@Column(default: Date()) let v: Date",
      expandedMember: "let v: Date",
      message: fixedDateMessage,
      column: 5
    ),
    schemaError(
      "Date.now default",
      member: "@Column(default: Date.now) let v: Date",
      expandedMember: "let v: Date",
      message: fixedDateMessage,
      column: 5
    ),
    schemaError(
      "Date.init() default",
      member: "@Column(default: Date.init()) let v: Date",
      expandedMember: "let v: Date",
      message: fixedDateMessage,
      column: 5
    ),
    schemaError(
      "qualified Date() default",
      member: "@Column(default: Foundation.Date()) let v: Foundation.Date",
      expandedMember: "let v: Foundation.Date",
      message: fixedDateMessage,
      column: 5
    ),
    schemaError(
      "Date() default on an optional",
      member: "@Column(default: Date()) let v: Date?",
      expandedMember: "let v: Date?",
      message: fixedDateMessage,
      column: 5
    ),
    schemaError(
      "Date() default on a type alias",
      member: "@Column(default: Date()) let v: Timestamp",
      expandedMember: "let v: Timestamp",
      message: fixedDateMessage,
      column: 5
    ),
    schemaError(
      "Date.now default on a type alias",
      member: "@Column(default: Date.now) let v: Timestamp",
      expandedMember: "let v: Timestamp",
      message: fixedDateMessage,
      column: 5
    ),
    schemaError(
      "default relative to now",
      member: "@Column(default: Date(timeIntervalSinceNow: 0)) let v: Date",
      expandedMember: "let v: Date",
      message: fixedDateMessage,
      column: 5
    ),
    schemaError(
      "default relative to another date",
      member: "@Column(default: Date(timeInterval: 0, since: start)) let v: Date",
      expandedMember: "let v: Date",
      message: fixedDateMessage,
      column: 5
    ),
    schemaError(
      "default from a computed interval",
      member: "@Column(default: Date(timeIntervalSince1970: seconds())) let v: Date",
      expandedMember: "let v: Date",
      message: fixedDateMessage,
      column: 5
    ),
    schemaError(
      "default moved from a fixed date",
      member: "@Column(default: Date.distantPast.addingTimeInterval(seconds())) let v: Date",
      expandedMember: "let v: Date",
      message: fixedDateMessage,
      column: 5
    ),
    schemaError(
      "named Date default",
      member: "@Column(default: launchDate) let v: Date",
      expandedMember: "let v: Date",
      message: fixedDateMessage,
      column: 5
    ),

    // Placements reported by @Column, where @Schema still generates the valid columns
    InvalidMacroCase(
      name: "@Column outside a @Schema struct",
      source: """
        struct A {
            @Column let v: Int
        }
        """,
      expanded: """
        struct A {
            let v: Int
        }
        """,
      message: "@Column can only be used inside a @Schema struct",
      line: 2,
      column: 5
    ),
    InvalidMacroCase(
      name: "@Column in a struct nested inside a @Schema struct",
      source: """
        @Schema
        struct A {
            @Column let v: Int
            struct B {
                @Column let w: Int
            }
        }
        """,
      expanded: """
        struct A {
            let v: Int
            struct B {
                let w: Int
            }

            nonisolated static let v = Column<Int>(name: "v", table: "a")

            nonisolated static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)

            nonisolated struct Aliased: SQLTableAlias {
                typealias Table = A
                let sqlAlias: String
                var v: Column<Int> {
                    Column<Int>(name: "v", table: sqlAlias)
                }
            }

            nonisolated static func `as`(_ alias: String) -> Aliased {
                Aliased(sqlAlias: alias)
            }

            nonisolated struct Values<_Mode>: SQLColumnValues {
                var _assignments: [ColumnAssignment] = []
                init() {
                }
                @available(*, unavailable, message: "'v' is a column of type Int")
                static func v<T>(_ value: T) -> Values {
                    Values()
                }
                @available(*, unavailable, message: "'v' is a column of type Int")
                func v<T>(_ value: T) -> Values {
                    Values()
                }
                static func v(_ value: Int) -> Values {
                    Values().v(value)
                }
                func v(_ value: Int) -> Values {
                    _setting(A.v.set(value))
                }
                static func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                    Values().v(value)
                }
                func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                    _setting(A.v.set(value))
                }
                @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                static func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                    Values()
                }
                @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                    Values()
                }
            }

            typealias InsertValues = Values<SQLWrite.Insert>

            typealias UpdateValues = Values<SQLWrite.Update>

            nonisolated struct Columns: SQLTableColumns {
                let _column: any ColumnRepresentable
                private init(_ column: any ColumnRepresentable) {
                    _column = column
                }
                static var v: Columns {
                    Columns(A.v)
                }
            }
        }

        nonisolated extension A: SQLTable, SQLWritableTable {
        }
        """,
      message: "@Column can only be used inside a @Schema struct",
      line: 5,
      column: 9
    ),
    InvalidMacroCase(
      name: "@Column on a function",
      source: """
        @Schema
        struct A {
            @Column let v: Int
            @Column func f() {
            }
        }
        """,
      expanded: """
        struct A {
            let v: Int
            func f() {
            }

            nonisolated static let v = Column<Int>(name: "v", table: "a")

            nonisolated static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)

            nonisolated struct Aliased: SQLTableAlias {
                typealias Table = A
                let sqlAlias: String
                var v: Column<Int> {
                    Column<Int>(name: "v", table: sqlAlias)
                }
            }

            nonisolated static func `as`(_ alias: String) -> Aliased {
                Aliased(sqlAlias: alias)
            }

            nonisolated struct Values<_Mode>: SQLColumnValues {
                var _assignments: [ColumnAssignment] = []
                init() {
                }
                @available(*, unavailable, message: "'v' is a column of type Int")
                static func v<T>(_ value: T) -> Values {
                    Values()
                }
                @available(*, unavailable, message: "'v' is a column of type Int")
                func v<T>(_ value: T) -> Values {
                    Values()
                }
                static func v(_ value: Int) -> Values {
                    Values().v(value)
                }
                func v(_ value: Int) -> Values {
                    _setting(A.v.set(value))
                }
                static func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                    Values().v(value)
                }
                func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                    _setting(A.v.set(value))
                }
                @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                static func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                    Values()
                }
                @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                    Values()
                }
            }

            typealias InsertValues = Values<SQLWrite.Insert>

            typealias UpdateValues = Values<SQLWrite.Update>

            nonisolated struct Columns: SQLTableColumns {
                let _column: any ColumnRepresentable
                private init(_ column: any ColumnRepresentable) {
                    _column = column
                }
                static var v: Columns {
                    Columns(A.v)
                }
            }
        }

        nonisolated extension A: SQLTable, SQLWritableTable {
        }
        """,
      message: "@Column can only be applied to a stored property",
      line: 4,
      column: 5
    ),
    InvalidMacroCase(
      name: "@Column on a static property",
      source: """
        @Schema
        struct A {
            @Column let v: Int
            @Column static let s: Int = 1
        }
        """,
      expanded: """
        struct A {
            let v: Int
            static let s: Int = 1

            nonisolated static let v = Column<Int>(name: "v", table: "a")

            nonisolated static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)

            nonisolated struct Aliased: SQLTableAlias {
                typealias Table = A
                let sqlAlias: String
                var v: Column<Int> {
                    Column<Int>(name: "v", table: sqlAlias)
                }
            }

            nonisolated static func `as`(_ alias: String) -> Aliased {
                Aliased(sqlAlias: alias)
            }

            nonisolated struct Values<_Mode>: SQLColumnValues {
                var _assignments: [ColumnAssignment] = []
                init() {
                }
                @available(*, unavailable, message: "'v' is a column of type Int")
                static func v<T>(_ value: T) -> Values {
                    Values()
                }
                @available(*, unavailable, message: "'v' is a column of type Int")
                func v<T>(_ value: T) -> Values {
                    Values()
                }
                static func v(_ value: Int) -> Values {
                    Values().v(value)
                }
                func v(_ value: Int) -> Values {
                    _setting(A.v.set(value))
                }
                static func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                    Values().v(value)
                }
                func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                    _setting(A.v.set(value))
                }
                @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                static func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                    Values()
                }
                @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                    Values()
                }
            }

            typealias InsertValues = Values<SQLWrite.Insert>

            typealias UpdateValues = Values<SQLWrite.Update>

            nonisolated struct Columns: SQLTableColumns {
                let _column: any ColumnRepresentable
                private init(_ column: any ColumnRepresentable) {
                    _column = column
                }
                static var v: Columns {
                    Columns(A.v)
                }
            }
        }

        nonisolated extension A: SQLTable, SQLWritableTable {
        }
        """,
      message: "@Column cannot be applied to a static property",
      line: 4,
      column: 5
    ),
    InvalidMacroCase(
      name: "@Column on a computed property",
      source: """
        @Schema
        struct A {
            @Column let v: Int
            @Column var c: Int {
                1
            }
        }
        """,
      expanded: """
        struct A {
            let v: Int
            var c: Int {
                1
            }

            nonisolated static let v = Column<Int>(name: "v", table: "a")

            nonisolated static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)

            nonisolated struct Aliased: SQLTableAlias {
                typealias Table = A
                let sqlAlias: String
                var v: Column<Int> {
                    Column<Int>(name: "v", table: sqlAlias)
                }
            }

            nonisolated static func `as`(_ alias: String) -> Aliased {
                Aliased(sqlAlias: alias)
            }

            nonisolated struct Values<_Mode>: SQLColumnValues {
                var _assignments: [ColumnAssignment] = []
                init() {
                }
                @available(*, unavailable, message: "'v' is a column of type Int")
                static func v<T>(_ value: T) -> Values {
                    Values()
                }
                @available(*, unavailable, message: "'v' is a column of type Int")
                func v<T>(_ value: T) -> Values {
                    Values()
                }
                static func v(_ value: Int) -> Values {
                    Values().v(value)
                }
                func v(_ value: Int) -> Values {
                    _setting(A.v.set(value))
                }
                static func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                    Values().v(value)
                }
                func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                    _setting(A.v.set(value))
                }
                @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                static func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                    Values()
                }
                @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                    Values()
                }
            }

            typealias InsertValues = Values<SQLWrite.Insert>

            typealias UpdateValues = Values<SQLWrite.Update>

            nonisolated struct Columns: SQLTableColumns {
                let _column: any ColumnRepresentable
                private init(_ column: any ColumnRepresentable) {
                    _column = column
                }
                static var v: Columns {
                    Columns(A.v)
                }
            }
        }

        nonisolated extension A: SQLTable, SQLWritableTable {
        }
        """,
      message: "@Column cannot be applied to a computed property",
      line: 4,
      column: 5
    ),
    InvalidMacroCase(
      name: "@Column on a tuple pattern",
      source: """
        @Schema
        struct A {
            @Column let v: Int
            @Column let (x, y): (Int, Int)
        }
        """,
      expanded: """
        struct A {
            let v: Int
            let (x, y): (Int, Int)

            nonisolated static let v = Column<Int>(name: "v", table: "a")

            nonisolated static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)

            nonisolated struct Aliased: SQLTableAlias {
                typealias Table = A
                let sqlAlias: String
                var v: Column<Int> {
                    Column<Int>(name: "v", table: sqlAlias)
                }
            }

            nonisolated static func `as`(_ alias: String) -> Aliased {
                Aliased(sqlAlias: alias)
            }

            nonisolated struct Values<_Mode>: SQLColumnValues {
                var _assignments: [ColumnAssignment] = []
                init() {
                }
                @available(*, unavailable, message: "'v' is a column of type Int")
                static func v<T>(_ value: T) -> Values {
                    Values()
                }
                @available(*, unavailable, message: "'v' is a column of type Int")
                func v<T>(_ value: T) -> Values {
                    Values()
                }
                static func v(_ value: Int) -> Values {
                    Values().v(value)
                }
                func v(_ value: Int) -> Values {
                    _setting(A.v.set(value))
                }
                static func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                    Values().v(value)
                }
                func v(_ value: some SQLOperand<Int>) -> Values where _Mode == SQLWrite.Update {
                    _setting(A.v.set(value))
                }
                @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                static func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                    Values()
                }
                @available(*, unavailable, message: "an insert takes values, not columns or expressions: it has no row to read them from")
                func v(_ value: some SQLOperand) -> Values where _Mode == SQLWrite.Insert {
                    Values()
                }
            }

            typealias InsertValues = Values<SQLWrite.Insert>

            typealias UpdateValues = Values<SQLWrite.Update>

            nonisolated struct Columns: SQLTableColumns {
                let _column: any ColumnRepresentable
                private init(_ column: any ColumnRepresentable) {
                    _column = column
                }
                static var v: Columns {
                    Columns(A.v)
                }
            }
        }

        nonisolated extension A: SQLTable, SQLWritableTable {
        }
        """,
      message: "@Column requires a single named property",
      line: 4,
      column: 5
    ),
  ]
#endif
