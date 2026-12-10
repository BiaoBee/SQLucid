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
    @Column let age: Int?
    @Column(default: true) let active: Bool
    @Column let notes: String?

    // Not persisted because it is not annotated with @Column.
    let transientLabel: String
}
```

This generates typed column members, a schema value, and a conformance to `SQLTable`:

```swift
User.id
User.email
User.schema
User.as("u").email
```

A `@Column` property can't be named `schema`, `as` or `sqlAlias`, since `@Schema` generates members with those names. A `private` struct gets `fileprivate` members; a `private` struct nested in another type isn't supported, so make it `fileprivate`.

Only properties annotated with `@Column` are included in the generated schema.

### `@Column` options

`@Column` currently supports:

- `name:` to override the SQL column name
- `.primaryKey`
- `.unique`
- `default:`

A column is nullable when its property is optional, such as `let age: Int?`, and `NOT NULL` otherwise. A primary key can't be optional.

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
- comparisons between `Column<T>` and `Column<T>`, where an optional column compares with a non-optional one of the same type, and numeric types compare with each other
- comparisons on computed expressions, such as `name.upper() == "A"`
- boolean composition with `&&`, `||`, and `!`
- `IS NULL` / `IS NOT NULL`, also written `email == nil` and `email != nil` on an optional column. An optional value picks `=` or `IS NULL` when the query is built
- `IS` / `IS NOT`, which treat `NULL`s as equal: unlike `email != "x"`, `email.isNot("x")` matches rows where `email` is `NULL`
- `IN` / `NOT IN`
- `BETWEEN`
- `LIKE` / `NOT LIKE`
- common SQL function calls such as `LOWER`, `UPPER`, `LENGTH`, `ABS`, `COALESCE`, `COUNT`, `SUM`, `AVG`, `MIN`, and `MAX`, plus `COUNT(*)`

Expressions carry their SQL result type as `SQLExpression<Value>`, so `name.upper() == 5` and `WHERE { name }` are compile errors. A result that can be `NULL` is optional: `age.sum()` is a `SQLExpression<Int?>`, because `SUM` of no rows is `NULL`, and `age.sum().coalesce(with: 0)` is a `SQLExpression<Int>`.

## Building Queries

Queries are written like SQL, one clause per line, inside `Query { … }`. They read from `@Schema` types, using the `User` above:

```swift
let query = Query {
    SELECT {
        User.id
        User.name
    }
    FROM(User.self)
    WHERE {
        User.active == true
        User.name.like("%Swift%")
    }
}

let sql = SQLRenderer().render(query)
```

```sql
SELECT "users"."id", "users"."name" FROM "users" WHERE (("users"."active" = TRUE) AND ("users"."name" LIKE '%Swift%'))
```

The clauses come in SQL's order: `SELECT`, `FROM`, any number of `JOIN` and `LEFT_JOIN`, then an optional `WHERE`. Anything else is a compile error that says where the clause goes, such as `JOIN comes after FROM and before WHERE`. `SELECT(*)` selects every column, and `SELECT { COUNT(*) }` counts rows.

### Conditions

Each line of a `WHERE` or `JOIN` block is a condition, and the lines are joined with `AND`. Lines can use `if`, `if let`, `switch` and `for`, and a `WHERE` whose lines are all skipped is left out. A `JOIN` must keep at least one line, since a join without `ON` would pair every row with every row, so building the query stops if they are all skipped.

A search where every filter is optional:

```swift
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
```

`OR { }` joins its lines with `OR`, and `NOT { }` negates its lines joined with `AND`:

```swift
WHERE {
    User.active == true
    OR {
        User.notes == nil
        User.email.like("%@example.com")
    }
}
// WHERE (("users"."active" = TRUE) AND (("users"."notes" IS NULL) OR ("users"."email" LIKE '%@example.com')))
```

`&&`, `||` and `!` still work for short conditions on one line. Prefer one condition per line for longer ones: a mistake in a long `&&` chain can make the compiler give up instead of reporting it.

A group whose lines are all skipped means what it means in SQL. An empty `OR` matches nothing, as `isIn([])` renders `IN ()`, and `NOT` of an empty `OR` matches everything, like `isNotIn([])`. A `NOT` whose own lines are all skipped matches nothing, because its lines are joined with `AND`, which is true when there are none. To make a `NOT` optional, put the `if` outside it:

```swift
WHERE {
    if let banned { NOT { User.name == banned } }   // left out when banned is nil
    NOT { if let banned { User.name == banned } }   // FALSE when banned is nil
}
```

A whole clause can't be made conditional: `if flag { WHERE { … } }` doesn't compile, and the compiler says a result builder can't contain control flow there. Put the `if` inside the `WHERE`. `SELECT` blocks don't accept `if`, `switch` or `for`, so a query always returns the same columns.

### Joins and aliases

Columns generated by `@Schema` know their table, so queries always qualify them. Join a table by its type:

```swift
@Schema(name: "posts")
struct Post {
    @Column(.primaryKey) let id: Int
    @Column(name: "user_id") let userId: Int
    @Column let title: String
}

let query = Query {
    SELECT {
        User.name
        Post.title
    }
    FROM(User.self)
    JOIN(Post.self) { User.id == Post.userId }
    WHERE { Post.title.like("%Swift%") }
}
```

```sql
SELECT "users"."name", "posts"."title" FROM "users" INNER JOIN "posts" ON ("users"."id" = "posts"."user_id") WHERE ("posts"."title" LIKE '%Swift%')
```

`Post.as("p")` returns a `Post.Aliased` value with the same typed columns, qualified by the alias. An aliased table must be referenced by its alias, so use its columns rather than `Post.title`. This also makes self-joins possible without strings:

```swift
@Schema(name: "employees")
struct Employee {
    @Column(.primaryKey) let id: Int
    @Column let name: String
    @Column(name: "manager_id") let managerId: Int?
}

let manager = Employee.as("m")

let query = Query {
    SELECT {
        Employee.name
        manager.name
    }
    FROM(Employee.self)
    LEFT_JOIN(manager) { Employee.managerId == manager.id }
}
```

```sql
SELECT "employees"."name", "m"."name" FROM "employees" LEFT JOIN "employees" AS "m" ON ("employees"."manager_id" = "m"."id")
```

Nothing checks at compile time that a column's table is part of the query. Forgetting a join fails when SQLite prepares the statement, with `no such column: posts.title`.

A table written by hand, without `@Schema`, is queried by conforming a type to `SQLTable` and giving its columns `table:`, such as `Column<Int>(name: "id", table: "users")`. Columns without `table:` render unqualified.

## DDL

The package can render SQLite DDL from `TableSchema`.

```swift
let users = TableSchema(
    name: "users",
    columns: [
        Column<Int>(name: "id"),
        Column<String>(name: "email").unique(),
        Column<Bool>(name: "active").default(true),
        Column<Int?>(name: "age")
    ],
    primaryKey: ["id"],
    ifNotExists: true
)

let sql = SQLRenderer().renderCreateTable(users)
```

Rendered SQL:

```sql
CREATE TABLE IF NOT EXISTS "users" ("id" INTEGER NOT NULL, "email" TEXT NOT NULL UNIQUE, "active" INTEGER NOT NULL DEFAULT TRUE, "age" INTEGER, PRIMARY KEY ("id"))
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

To store `NULL` in an optional column, pass nil or an optional to `set`, or use `.null` in an insert:

```swift
let insertNull = users.insert([.integer(2), .text("Ada"), .null])

let notes = Column<String?>(name: "notes")
let clear = users.update(assignments: [notes.set(nil)])

let note: String? = "Optional values become NULL when nil"
let setNote = users.update(assignments: [notes.set(note)])
```

Setting a `NOT NULL` column to nil is a compile error: `set` on a `Column<String>` takes a `String`. A `.null` in an insert still reaches the database, which rejects it with a constraint error, except under `INSERT OR IGNORE`, which skips the row, and `INSERT OR REPLACE`, which uses the column's default if it has one.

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
