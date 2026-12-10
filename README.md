# SQL

`SQL` is a type-safe SQL DSL for Swift.

The project models SQL as Swift types instead of raw strings, with a macro-driven schema layer and a renderer that currently targets SQLite.

## Status

This repository is a work in progress and is not ready to be used yet. It can already build schemas, predicates, and SQLite DDL and DML statements, but the API, DSL, schema model, and renderer are still evolving.

## Goals

- Remove raw SQL strings from application code
- Keep schema and query construction type-safe
- Represent SQL as a structured AST
- Make schema definitions ergonomic with Swift macros
- Keep the implementation incremental and testable

## Current Scope

The repository currently includes:

- Swift type to SQL type mapping through `SQLRepresentable`
- Typed columns with `Column<T>`
- Macro-driven schema generation with `@Schema` and `@Column`
- Expression AST for predicates and SQL function calls
- Query building for `SELECT`, `WHERE`, and `JOIN`
- SQLite rendering for:
  - `SELECT`
  - `CREATE TABLE`
  - `DROP TABLE`
  - `CREATE INDEX`
  - `DROP INDEX`
  - `ALTER TABLE`
  - `INSERT`
  - `UPDATE`
  - `DELETE`
  - SQLite upsert forms

## Package Layout

- [Sources/SQL](Sources/SQL): public DSL, AST, schema model, and SQLite renderer
- [Sources/SQLMacrosPlugin](Sources/SQLMacrosPlugin): macro expansion implementation
- [Tests/SQLTests](Tests/SQLTests): API-style and rendering tests

## Core Ideas

The package is layered around a small compiler-like pipeline:

```text
Swift values and model types
    ↓
SQLRepresentable
    ↓
Column<T>
    ↓
Expression / Query / DDL / DML AST
    ↓
SQLRenderer
    ↓
SQLite SQL string
```

The important design rule is that the AST is the source of truth. SQL strings are a rendering target, not the primary representation.

## Defining Schema with Macros

Use `@Schema` on a model and mark persisted fields with `@Column`.

```swift
import SQL

@Schema(name: "users", ifNotExists: true)
struct User {
    @Column(.primaryKey) let id: Int
    @Column(.unique) let email: String
    @Column(default: "Anonymous") let name: String
    @Column(.nullable) let age: Int
    @Column(default: true) let active: Bool
    @Column let notes: String?

    // Not persisted because it is not annotated with @Column.
    let transientLabel: String
}
```

This generates typed column members and a schema value:

```swift
User.id
User.email
User.schema
```

Only properties annotated with `@Column` are included in the generated schema.

### `@Column` options

`@Column` currently supports:

- `name:` to override the SQL column name
- `.primaryKey`
- `.unique`
- `.nullable`
- `default:`

Example:

```swift
@Column(name: "isbn_code") let isbn: String
@Column(.primaryKey) let id: Int
@Column(default: true) let active: Bool
```

For composite primary keys, use the `@Schema(primaryKey:)` escape hatch. It takes SQL column names, and replaces `.primaryKey` on individual columns:

```swift
@Schema(primaryKey: ["user_id", "role"])
struct Membership {
    @Column(name: "user_id") let userId: Int
    @Column let role: String
}
```

## Building Expressions

Expressions are modeled as an AST and later rendered to SQL.

```swift
let age = Column<Int>(name: "age")
let active = Column<Bool>(name: "active")
let name = Column<String>(name: "name")

let predicate =
    (age > 18)
    && (active == true)
    && name.like("%Swift%")
```

Supported expression building currently includes:

- comparisons between `Column<T>` and `T`
- comparisons between `Column<T>` and `Column<T>`
- comparisons on computed expressions, such as `name.upper() == "A"`
- boolean composition with `&&`, `||`, and `!`
- `IS NULL` / `IS NOT NULL`
- `IN` / `NOT IN`
- `BETWEEN`
- `LIKE` / `NOT LIKE`
- common SQL function calls such as `LOWER`, `UPPER`, `LENGTH`, `ABS`, `COALESCE`, `COUNT`, `SUM`, `AVG`, `MIN`, and `MAX`, plus `COUNT(*)`

Expressions carry their SQL result type as `SQLExpression<Value>`, so `name.upper() == 5` and `.where(name)` are compile errors.

## Building Queries

The current query layer focuses on `SELECT`, `WHERE`, and joins.

```swift
let users = TableSchema(
    name: "users",
    columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "name"),
        Column<Bool>(name: "active")
    ],
    primaryKey: ["id"]
)

let query = users
    .select([
        Column<Int>(name: "id"),
        Column<String>(name: "name")
    ])
    .where((Column<Bool>(name: "active") == true) && (Column<String>(name: "name").like("%Swift%")))

let sql = SQLRenderer().render(query)
```

Rendered SQL:

```sql
SELECT "id", "name" FROM "users" WHERE (("active" = TRUE) AND ("name" LIKE '%Swift%'))
```

### Aliases and joins

```swift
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
```

## DDL

The package can render SQLite DDL from `TableSchema`.

```swift
let users = TableSchema(
    name: "users",
    columns: [
        Column<Int>(name: "id").notNull(),
        Column<String>(name: "email").notNull().unique(),
        Column<Bool>(name: "active").notNull().default(true)
    ],
    primaryKey: ["id"],
    ifNotExists: true
)

let sql = SQLRenderer().renderCreateTable(users)
```

Rendered SQL:

```sql
CREATE TABLE IF NOT EXISTS "users" ("id" INTEGER NOT NULL, "email" TEXT NOT NULL UNIQUE, "active" INTEGER NOT NULL DEFAULT TRUE, PRIMARY KEY ("id"))
```

Additional SQLite DDL support currently includes:

- `DROP TABLE`
- `CREATE INDEX`
- `DROP INDEX`
- `ALTER TABLE ... RENAME TO ...`
- `ALTER TABLE ... RENAME COLUMN ... TO ...`
- `ALTER TABLE ... ADD COLUMN ...`

## DML

The package also includes SQLite-oriented DML builders.

### Insert

```swift
let users = TableSchema(
    name: "users",
    columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "name"),
        Column<Int>(name: "age")
    ],
    primaryKey: ["id"]
)

let insert = users.insert([
    .integer(1),
    .text("Biao"),
    .integer(18)
])
```

### Update

```swift
let name = Column<String>(name: "name")
let age = Column<Int>(name: "age")

let update = users.update(
    assignments: [
        name.set("Updated"),
        age.set(21)
    ],
    where: age > 18
)
```

To store `NULL`, use `.null` in an insert, or pass nil or an optional to `set`:

```swift
let insertNull = users.insert([.integer(2), .text("Ada"), .null])

let notes = Column<String>(name: "notes")
let clear = users.update(assignments: [notes.set(nil)])

let note: String? = "Optional values become NULL when nil"
let setNote = users.update(assignments: [notes.set(note)])
```

Setting a `NOT NULL` column to nil renders `NULL` and leaves enforcement to the database. SQLite rejects the statement with a constraint error and changes nothing, except under `UPDATE OR IGNORE`, which skips the row, and `UPDATE OR REPLACE`, which uses the column's default if it has one. To test for `NULL` in a query, use `isNull` and `isNotNull`.

### Delete

```swift
let delete = users.delete(where: Column<Int>(name: "age") < 18)
```

### Upsert

```swift
let upsert = users
    .insert(columns: ["id", "name"], rows: [[.integer(1), .text("Biao")]])
    .onConflictDoNothing(columns: ["id"])
```

## Rendering

`SQLRenderer` is the current SQL backend.

```swift
let renderer = SQLRenderer()

renderer.render(query)
renderer.renderCreateTable(users)
renderer.render(.dropTable(name: "users", ifExists: true))
renderer.render(.insert(insert))
```

The current renderer is SQLite-focused:

- booleans are rendered as `TRUE` / `FALSE`
- SQLite column types are used for schema output
- SQLite-specific insert and upsert forms are supported

## Testing

The project is backed by focused API-shape and SQL rendering tests in [Tests/SQLTests](Tests/SQLTests).

Run the suite with:

```bash
swift test
```

## Current Limitations

This is still an intentionally narrow DSL. Some notable gaps today:

- no execution layer or database adapter
- no migrations or schema diffing
- no `ORDER BY`, `LIMIT`, `GROUP BY`, or `HAVING` yet
- no subqueries or `CASE` expressions yet
- no dialect abstraction beyond the current SQLite renderer

## Next Directions

Natural next steps for the project are:

- richer `@Column` options such as `autoIncrement` or foreign keys
- migration and schema diff support
- broader query support such as ordering, pagination, and grouping
- renderer abstraction for additional SQL dialects

## License

Copyright 2026 Biao Luo

Licensed under the [Apache License, Version 2.0](LICENSE).
