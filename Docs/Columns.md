# Columns

How `@Column` turns a property of a `@Schema` struct into a column. For an overview, see the [README](../README.md#defining-schema-with-macros).

## Options

`@Column` currently supports:

- `name:` to override the SQL column name
- `.primaryKey`
- `.unique`
- `.autoIncrement`, with `.primaryKey`: see [Ids that are never reused](#ids-that-are-never-reused)
- `default:`, which for a `Date` must be a fixed date: see [Defaults](#defaults)
- `references:`, with `column:`, `onDelete:` and `onUpdate:`: see [Foreign keys](#foreign-keys)

A column is nullable when its property is optional, such as `let age: Int?`, and `NOT NULL` otherwise. A primary key can't be optional.

Example:

```swift
@Column(name: "isbn_code") let isbn: String
@Column(.primaryKey) let id: Int
@Column(default: true) let active: Bool
```

## Custom types

A column can be `Int`, `Int64`, `Double`, `String`, `Bool`, `Date`, `Data`, or a type of your own that conforms to `SQLRepresentable` by naming how it is stored. `Int` is 32 bits on Apple Watch models with `arm64_32`, so use `Int64` for values that may not fit, such as large ids or times in milliseconds:

```swift
enum Role: String, SQLRepresentable, Sendable {
  case admin, member
  static let sqlType: SQLType = .text
  static func sqlValue(_ value: Role) -> SQLValue { .text(value.rawValue) }
}
```

A conformance is never isolated to an actor, since rendering can run on any thread. In a module with MainActor default isolation, a conformance written in an extension must say so, or it doesn't compile:

```swift
nonisolated extension Score: SQLRepresentable { … }
```

## Defaults

A default is written into `CREATE TABLE`, so it can't mean "now". `@Column(default: Date())` doesn't compile: every row would get the time the app created the schema. A `Date` takes `Date.distantPast`, `Date.distantFuture`, or an interval written as a number:

```swift
@Column(default: Date(timeIntervalSince1970: 0)) let syncedAt: Date
```

For the current time, set the column in each insert, such as `.createdAt(Date())`. The macro can't check inside your own types or a hand-written `.default(…)`, so keep those values fixed too.

## Ids that are never reused

SQLite generates the id when you insert a row without one, as long as the primary key is a single `Int` or `Int64`. It can give a new row the id of a deleted one. If an id must never be used twice, such as an invoice number, add `.autoIncrement`:

```swift
@Column(.primaryKey, .autoIncrement) let id: Int
// "id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT
```

It makes inserts slightly slower, so leave it out otherwise. It needs an `Int` or `Int64` that is the table's only primary key, which is checked at compile time.

## Composite primary keys

For composite primary keys, use the `@Schema(primaryKey:)` escape hatch. It takes SQL column names, and replaces `.primaryKey` on individual columns:

```swift
@Schema(primaryKey: ["user_id", "role"])
struct Membership {
  @Column(name: "user_id") let userId: Int
  @Column let role: String
}
```

## Foreign keys

`references:` makes a column a foreign key to another table, or to its own:

```swift
@Schema(name: "comments")
struct Comment {
  @Column(.primaryKey) let id: Int
  @Column(name: "user_id", references: User.self, onDelete: .cascade) let userId: Int
  @Column(name: "reply_to", references: Comment.self, onDelete: .setNull) let replyTo: Int?
  @Column(name: "author_email", references: User.self, column: "email") let authorEmail: String
}
// … "user_id" INTEGER NOT NULL REFERENCES "users" ("id") ON DELETE CASCADE, …
```

**SQLite ignores foreign keys until a connection runs `PRAGMA foreign_keys = ON`.** Run it each time you open the database. This library doesn't open connections, so it can't do it for you.

- `column:` is the Swift name of the referenced property, `"id"` unless you say otherwise. The compiler checks that it exists and has the same type, apart from being optional
- The referenced column must be a primary key on its own, or `.unique`. This isn't checked when you compile: SQLite reports a `foreign key mismatch` when you write to the table
- `onDelete:` and `onUpdate:` say what happens to this row when the referenced one is deleted or its column changes: `.cascade`, `.restrict`, `.setNull`, `.setDefault` or `.noAction`, which is what SQLite does without one. `.setNull` needs an optional property, and `.setDefault` a `default:` or an optional one. Both are checked at compile time
- SQLite doesn't index a foreign key by itself. Add an index when the table is large, so that deleting a referenced row doesn't scan it: `Comment.index(name: "comments_user", columns: .userId)`
- `ADD COLUMN` takes a foreign key only without a default, so it must be optional. Otherwise `render` throws `SQLRenderError.foreignKeyWithDefaultAdded`

In a hand-written schema, call `references` on the column: `Column<Int>(name: "user_id").references(User.id, onDelete: .cascade)`.

## Names

A `@Column` property can't be named `schema`, `as`, `sqlAlias`, `_assignments`, `_setting`, `Values`, `InsertValues`, `UpdateValues`, `Aliased` or `Columns`, or have its struct's name, since `@Schema` generates members with those names. For the same reason the struct can't declare a nested type with one of the type names among them, and a column of your own type with one of those names must be written with its module, such as `MyApp.Values`. The macro reports each of these. It also reports two column names that differ only in ASCII case, such as `id` and `ID`, since SQLite treats them as one name, and a `@Column` inside `#if`, since the macro can't tell which branch is compiled and would leave the column out of the table.
