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

            public static let id = Column<Int>(name: "id")

            public static let name = Column<String?>(name: "display_name").unique()

            public static let active = Column<Bool>(name: "active").default(true)

            public static let age = Column<Int?>(name: "age")

            public static let schema = TableSchema(name: "users", columns: [id, name, active, age], primaryKey: ["id"], ifNotExists: true)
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

            static let id = Column<Int>(name: "id")

            static let schema = TableSchema(name: "book", columns: [id], primaryKey: [], ifNotExists: false)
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

            static let v = Column<Int?>(name: "v")

            static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)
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

            static let v = Column<String?>(name: "v")

            static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)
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

            static let `order` = Column<Int>(name: "order")

            static let schema = TableSchema(name: "a", columns: [`order`], primaryKey: [], ifNotExists: false)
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

            static let userId = Column<Int>(name: "user_id")

            static let role = Column<String>(name: "role")

            static let schema = TableSchema(name: "membership", columns: [userId, role], primaryKey: ["user_id", "role"], ifNotExists: false)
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
          static let shared = 2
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
            static let shared = 2
            var computed: Int {
                1
            }
            func method() {
            }

            static let v = Column<Int>(name: "v")

            static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)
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

            static let v = Column<Int>(name: "v")

            static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)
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
    message: "@Column flags must be written directly: .primaryKey or .unique",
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

  // Types
  schemaError(
    "array type",
    member: "@Column let v: [Int]",
    expandedMember: "let v: [Int]",
    message: "@Column does not support type '[Int]': column types must conform to SQLRepresentable",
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
    message: "@Column does not support type '[Int]': column types must conform to SQLRepresentable",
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
      "a @Column property cannot be named 'schema': @Schema generates a static member with that name",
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
    "wrong default for Double",
    member: #"@Column(default: "x") let v: Double"#,
    expandedMember: "let v: Double",
    message: "default for Double must be a numeric literal",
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

          static let v = Column<Int>(name: "v")

          static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)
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

          static let v = Column<Int>(name: "v")

          static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)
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

          static let v = Column<Int>(name: "v")

          static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)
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

          static let v = Column<Int>(name: "v")

          static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)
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

          static let v = Column<Int>(name: "v")

          static let schema = TableSchema(name: "a", columns: [v], primaryKey: [], ifNotExists: false)
      }
      """,
    message: "@Column requires a single named property",
    line: 4,
    column: 5
  ),
]
