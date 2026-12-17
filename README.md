# SQLucid

[![Swift 6.2+](https://img.shields.io/badge/Swift-6.2%2B-F05138.svg)](https://swift.org)
[![Platforms](https://img.shields.io/badge/Platforms-iOS%2015%20%7C%20macOS%2012%20%7C%20tvOS%2015%20%7C%20watchOS%209%20%7C%20visionOS%201-0A84FF.svg)](https://github.com/BiaoBee/SQLucid)
[![Release](https://img.shields.io/github/v/release/BiaoBee/SQLucid)](https://github.com/BiaoBee/SQLucid/releases)
[![License](https://img.shields.io/github/license/BiaoBee/SQLucid)](https://github.com/BiaoBee/SQLucid/blob/main/LICENSE)

SQLucid is a Swift package for writing SQLite SQL as typed Swift instead of
strings. A `@Schema` macro turns a struct into a table, and queries, inserts,
updates and deletes are written like SQL, so a wrong column, a value of the
wrong type or a clause out of order is a compile error.

SQLucid writes SQL and doesn't run it. `SQLRenderer` returns each statement as
SQL with `?` placeholders and the values to bind, and your app runs it with
SQLite's C API or a library of its choice.

## Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Quick Start](#quick-start)
- [Safety](#safety)
- [Defining Schema with Macros](#defining-schema-with-macros)
  - [Columns](#columns)
- [Building Expressions](#building-expressions)
  - [Arithmetic](#arithmetic)
- [Building Queries](#building-queries)
  - [Conditions](#conditions)
  - [Distinct rows](#distinct-rows)
  - [Grouping](#grouping)
  - [Sorting](#sorting)
  - [Limiting](#limiting)
  - [Joins and aliases](#joins-and-aliases)
- [DDL](#ddl)
- [DML](#dml)
  - [Insert](#insert)
  - [Update](#update)
  - [Delete](#delete)
  - [Upsert](#upsert)
- [Rendering](#rendering)
  - [Long and nested expressions](#long-and-nested-expressions)
- [Supported SQL](#supported-sql)
- [Stability and Limitations](#stability-and-limitations)
  - [Roadmap](#roadmap)
- [Development](#development)
  - [Package Layout](#package-layout)
  - [Design](#design)
  - [Testing](#testing)
- [References](#references)
- [License](#license)

## Features

- `@Schema` and `@Column` turn a struct into a table: typed columns, primary keys, `UNIQUE`, defaults, `AUTOINCREMENT` and foreign keys.
- Queries written like SQL: `Query { SELECT … FROM … JOIN … WHERE … GROUP_BY … HAVING … ORDER_BY … LIMIT … }`.
- Typed writes: `User.insert { .id(1) }`, `User.update(where:) { … }`, `User.delete(where:)` and upserts.
- DDL: `CREATE TABLE`, `DROP TABLE`, `CREATE INDEX`, `DROP INDEX` and `ALTER TABLE`.
- Typed expressions, `SQLExpression<Value>`, with comparisons, arithmetic, text functions and aggregates.
- Every value bound: rendered SQL holds only `?`, and the values come separately.
- Mistakes the types can catch are compile errors. Mistakes that depend on values make rendering throw `SQLRenderError`.
- Works in modules with MainActor default isolation, the default for new Xcode apps.
- `Int64` columns, since `Int` is 32 bits on some Apple Watch models.
- No dependencies but swift-syntax, which the macros need.

## Requirements

- Swift 6.2 or later, which is Xcode 26 or later
- macOS 12, iOS 15, tvOS 15, watchOS 9 or visionOS 1
- Linux isn't supported yet

## Installation

In Xcode, choose **File > Add Package Dependencies**, enter
`https://github.com/BiaoBee/SQLucid`, and add the `SQLucid` library to your
app's target.

In a `Package.swift`:

```swift
// swift-tools-version: 6.2

import PackageDescription

let package = Package(
  name: "Example",
  platforms: [.macOS(.v12)],
  dependencies: [
    .package(url: "https://github.com/BiaoBee/SQLucid.git", from: "0.1.0")
  ],
  targets: [
    .executableTarget(
      name: "Example",
      dependencies: [.product(name: "SQLucid", package: "SQLucid")]
    )
  ]
)
```

Then import the library:

```swift
import SQLucid
```

`@Schema` is a macro, so the first clean build also builds swift-syntax. On an
M1 Pro, a debug build of a new app took about 10 seconds with SwiftPM's
prebuilt swift-syntax, and about 25 seconds without it. A release build takes
longer.

## Quick Start

```swift
import SQLucid

@Schema(name: "users")
struct User {
  @Column(.primaryKey) let id: Int
  @Column(.unique) let email: String
  @Column let name: String?
}

let renderer = SQLRenderer()

print(try renderer.renderCreateTable(User.schema))
// CREATE TABLE "users" ("id" INTEGER NOT NULL, "email" TEXT NOT NULL UNIQUE, "name" TEXT, PRIMARY KEY ("id"))

let insert = try renderer.render(User.insert { .id(1).email("ada@example.com").name("Ada") })
print(insert.sql)
// INSERT INTO "users" ("id", "email", "name") VALUES (?, ?, ?)
// insert.arguments: [.integer(1), .text("ada@example.com"), .text("Ada")]

let query = try renderer.render(
  Query {
    SELECT { User.name }
    FROM(User.self)
    WHERE { User.email == "ada@example.com" }
  })
print(query.sql)
// SELECT "users"."name" FROM "users" WHERE ("users"."email" = ?)
// query.arguments: [.text("ada@example.com")]
```

Prepare each statement's `sql` with SQLite and bind its `arguments` in order: see [Rendering](#rendering).

## Safety

- `render` binds every value: the SQL holds only `?`, so a value can't change what a statement does, and one prepared statement can be reused
- Table, column and alias names are always quoted and escaped. They come from your code, not from values, and a name with a NUL character stops the app
- `renderInline` writes values into the SQL as escaped literals, for logs, tests and DDL. Run what `render` returns instead, so values stay bound
- A misspelt column of a hand-written table without `table:` can read as text on Apple's SQLite: see [hand-written tables](#joins-and-aliases)

## Defining Schema with Macros

Use `@Schema` on a model and mark persisted fields with `@Column`.

```swift
import SQLucid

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

This generates typed column members, a schema value, a `Values` type for writing rows, a `Columns` type for naming columns with a leading dot, and conformances to `SQLTable` and `SQLWritableTable`:

```swift
User.id
User.email
User.schema
User.as("u").email
User.insert { .id(1) }
User.index(name: "users_email", columns: .email)
```

The macro also rejects some names and placements of columns: see [Names](Docs/Columns.md#names). A `private` struct gets `fileprivate` members; a `private` struct nested in another type isn't supported, so make it `fileprivate`.

Only properties annotated with `@Column` are included in the generated schema. `@Schema(name:)` sets the table name; without it, the table is named after the type in lowercase, so `struct User` is `user`.

Models work in a module with MainActor default isolation, the default for new Xcode apps, and render on any thread. A custom column type there needs one annotation: see [Custom types](Docs/Columns.md#custom-types).

### Columns

`@Column` takes `name:` for the SQL name, the flags `.primaryKey`, `.unique` and `.autoIncrement`, a `default:`, and `references:` for a foreign key. A column is nullable when its property is optional, and `NOT NULL` otherwise:

```swift
@Column(name: "isbn_code") let isbn: String
@Column(.primaryKey) let id: Int
@Column(default: true) let active: Bool
```

**SQLite ignores foreign keys until a connection runs `PRAGMA foreign_keys = ON`.** Run it each time you open the database.

See [Columns](Docs/Columns.md) for each option, `Date` defaults, composite primary keys, foreign keys, and the names a column can't have.

## Building Expressions

Columns and expressions are typed by the value they hold. Using the `User` above:

```swift
let adults = User.age > 18                           // SQLExpression<Bool>
let shout = User.name.upper()                        // SQLExpression<String>
let total = User.age.sum().coalesce(with: 0)         // SQLExpression<Int>
let predicate = (User.age > 18) && (User.active == true) && User.name.like("%Swift%")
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
- arithmetic with `+`, `-`, `*`, `/` and `%`: see [Arithmetic](#arithmetic)
- common SQL function calls such as `LOWER`, `UPPER`, `LENGTH`, `ABS`, `COALESCE`, `COUNT`, `SUM`, `AVG`, `MIN`, and `MAX`, plus `COUNT(*)`

Expressions carry their SQL result type as `SQLExpression<Value>`, so `User.name.upper() == 5` and `WHERE { User.name }` are compile errors. A result that can be `NULL` is optional: `User.age.sum()` is a `SQLExpression<Int?>`, because `SUM` of no rows is `NULL`, and `User.age.sum().coalesce(with: 0)` is a `SQLExpression<Int>`.

### Arithmetic

`+`, `-`, `*`, `/` and `%` work on numeric columns, expressions and values, so an update can count up in one statement:

```swift
User.update(where: User.id == 1) { old in
  .age(old.age + 1)
}
// UPDATE "users" SET "age" = ("users"."age" + ?) WHERE ("users"."id" = ?)
```

- A result is optional when either side is
- Dividing by a value, as in `old.score / parts`, makes `render` throw `SQLRenderError.divisionByZero` when the value is 0
- Dividing by a column or expression is always optional, because SQLite returns `NULL` for each row where it is 0. To store the result in a `NOT NULL` column, give it a fallback: `(old.total / old.count).coalesce(with: 0)`. `%` follows the same rules as `/`
- `Int / Int` drops the remainder, as in Swift. `User.age.asDouble() / 2` keeps it
- `Int`, `Int64` and `Double` don't mix, as in Swift. Convert an integer side with `asDouble()`, which renders `CAST(… AS REAL)`: `price * quantity.asDouble()`
- An integer result too large for 64 bits becomes a `REAL` in SQLite, without an error, even in an `INTEGER` column

Keep each expression short. A type mistake in one with five or more terms can make the compiler give up instead of reporting it.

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

let statement = try SQLRenderer().render(query)
```

`render` returns the SQL with a `?` for each value, and the values to bind, in order:

```swift
statement.sql
// SELECT "users"."id", "users"."name" FROM "users" WHERE (("users"."active" = ?) AND ("users"."name" LIKE ?))
statement.arguments
// [.integer(1), .text("%Swift%")]
```

`renderInline(query)` writes the values into the SQL instead, for logs and tests. The examples below show SQL that way:

```sql
SELECT "users"."id", "users"."name" FROM "users" WHERE (("users"."active" = TRUE) AND ("users"."name" LIKE '%Swift%'))
```

The clauses come in SQL's order: `SELECT` or `SELECT_DISTINCT`, `FROM`, any number of `JOIN` and `LEFT_JOIN`, then an optional `WHERE`, `GROUP_BY`, `ORDER_BY` and `LIMIT`. A `HAVING` can follow `GROUP_BY`. Anything else is a compile error that says where the clause goes, such as `JOIN comes after FROM and before WHERE`. `SELECT(*)` selects every column, and `SELECT { COUNT(*) }` counts rows.

### Conditions

Each line of a `WHERE` or `JOIN` block is a condition, and the lines are joined with `AND`. `WHERE` lines can use `if`, `if let`, `switch` and `for`, and a `WHERE` whose lines are all skipped is left out. `JOIN` and `LEFT_JOIN` lines can't, which is a compile error: a join whose lines were all skipped would have no `ON` and pair every row with every row. Put an optional condition in `WHERE`, or inside an `OR { }` or `NOT { }` group in the join. For a `LEFT_JOIN`, moving a condition to `WHERE` changes the result: in `ON`, a left row without a match is kept with `NULL`s, and in `WHERE`, it is filtered out.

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

### Distinct rows

`SELECT_DISTINCT` takes the place of `SELECT`, and returns each distinct row once:

```swift
Query {
  SELECT_DISTINCT { User.name }
  FROM(User.self)
}
// SELECT DISTINCT "users"."name" FROM "users"
```

It compares whole rows, so with two columns it returns each pair once, and it treats `NULL`s as equal. `SELECT_DISTINCT(*)` compares every column.

### Grouping

`GROUP_BY` makes one row of all the rows that have the same values for its lines, and functions such as `COUNT(*)`, `count()` and `sum()` work on each group. `HAVING` then filters the groups, as `WHERE` filters rows before they are grouped. The number of posts of each active user with fewer than 10:

```swift
Query {
  SELECT {
    User.name
    Post.id.count()
  }
  FROM(User.self)
  LEFT_JOIN(Post.self) { User.id == Post.userId }
  WHERE { User.active == true }
  GROUP_BY {
    User.id
    User.name
  }
  HAVING { Post.id.count() < 10 }
  ORDER_BY { Post.id.count().descending() }
}
```

```sql
SELECT "users"."name", COUNT("posts"."id") FROM "users" LEFT JOIN "posts" ON ("users"."id" = "posts"."user_id") WHERE ("users"."active" = TRUE) GROUP BY "users"."id", "users"."name" HAVING (COUNT("posts"."id") < 10) ORDER BY COUNT("posts"."id") DESC
```

`HAVING` lines work as `WHERE` lines do, with `if`, `if let`, `switch`, `for`, `OR { }` and `NOT { }`. `GROUP_BY` lines can't use control flow, since skipping one would change what each row stands for. `HAVING` without `GROUP_BY` is a compile error, because SQLite before 3.39 rejects it.

Two mistakes compile, because the types don't track which expressions are aggregates. An aggregate in `WHERE` or `GROUP_BY` fails when SQLite prepares the statement. A selected column that isn't in `GROUP_BY` runs, but SQLite takes its value from any row of the group.

### Sorting

Each line of an `ORDER_BY` block is a column or expression with its direction, and later lines break ties in earlier ones. Lines can use `if`, `if let`, `switch` and `for`, and an `ORDER_BY` whose lines are all skipped is left out:

```swift
func users(newestFirst: Bool) -> Query {
  Query {
    SELECT(*)
    FROM(User.self)
    WHERE { User.active == true }
    ORDER_BY {
      if newestFirst { User.id.descending() }
      User.name.lower().ascending()
    }
  }
}
// users(newestFirst: true):
// … ORDER BY "users"."id" DESC, LOWER("users"."name") ASC
```

The direction is required: `ORDER_BY { User.name }` is a compile error. SQLite sorts `NULL` before every other value, so it comes first ascending and last descending. To sort it last ascending, sort by `isNull` first:

```swift
ORDER_BY {
  User.age.isNull.ascending()
  User.age.ascending()
}
```

### Limiting

`LIMIT(20)` returns at most 20 rows, and `LIMIT(20, offset: 40)` skips 40 rows first:

```swift
func users(page: Int) -> Query {
  Query {
    SELECT(*)
    FROM(User.self)
    ORDER_BY { User.id.ascending() }
    LIMIT(20, offset: page * 20)
  }
}

let statement = try SQLRenderer().render(users(page: 2))
// statement.sql:
// SELECT * FROM "users" ORDER BY "users"."id" ASC LIMIT ? OFFSET ?
// statement.arguments: [.integer(20), .integer(40)]
```

Sort by something unique, such as the primary key, as the last `ORDER_BY` line. Otherwise SQL doesn't promise the same order each time, and a row can appear on two pages or none.

A negative limit or offset makes `render` throw `SQLRenderError.negativeRowCount`. SQLite would read a negative limit as no limit, and return every row.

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

A table written by hand, without `@Schema`, is queried by conforming a type to `SQLTable` and giving its columns `table:`, such as `Column<Int>(name: "id", table: "users")`. Columns without `table:` render unqualified. Apple's SQLite reads an unknown name in double quotes as text, so a misspelt unqualified column returns its own name in every row instead of failing. Turning off `SQLITE_DBCONFIG_DQS_DML` with `sqlite3_db_config` when you open a connection makes SQLite reject it. Swift doesn't import that function, since it's variadic, so call it from a small C function. Writing to it also needs `SQLWritableTable`: an `InsertValues` and an `UpdateValues` type with a method per column, a `Columns` type with a static member per column, and an `Aliased` type with `as(_:)`, as `@Schema` generates. A hand-written `TableSchema` also has `index(name:columns:)`, which takes its column values, such as `users.index(name: "users_email", columns: email)`.

## DDL

The package renders SQLite DDL from a `TableSchema`. `@Schema` generates one for each model, so `SQLRenderer().renderCreateTable(User.schema)` creates the `users` table above. A schema can also be written by hand:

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

let sql = try SQLRenderer().renderCreateTable(users)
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

An index names at least one of the table's columns, with a leading dot, and `ADD COLUMN` takes a default for a `NOT NULL` column, which SQLite needs for the existing rows. All of this is checked at compile time, including that each index column belongs to the table:

```swift
User.index(name: "users_email", columns: .email, isUnique: true)
User.index(name: "users_name_age", columns: .name, .age)

User.schema.addColumn(Column<String?>(name: "bio"))              // nullable: no default needed
User.schema.addColumn(Column<Int>(name: "score"), default: 0)    // NOT NULL: default: is required
```

**Before renaming a table, run `PRAGMA legacy_alter_table = OFF` on the connection.** Apple's SQLite has it on, and then `rename(to:)` leaves other parts of the database on the old name:

| With `legacy_alter_table` on | Foreign key references | Views and trigger bodies |
|---|---|---|
| `foreign_keys` off, SQLite's default | old name | old name |
| `foreign_keys` on | new name | old name |

With it off, all of them follow the new name. It works inside a transaction too. This library doesn't open connections, so it can't set it for you:

```sql
PRAGMA legacy_alter_table = OFF;
ALTER TABLE "users" RENAME TO "accounts";
```

With it off, SQLite also refuses the rename if a view in the database is already broken, and names the view.

## DML

Writes start from the table type, and each line of a block sets one column with a leading dot: `.name("Ada")`. A line takes the column's type, so values can't be swapped or given the wrong type, and typing `.` lists the table's columns.

### Insert

Columns left out get their default, and a line can use `if`, `if let` or `switch`:

```swift
let insert = User.insert {
  .id(1)
  .email("ada@example.com")
  .notes(note)          // note: String?, nil stores NULL
  if let age {
    .age(age)         // left out when nil: the column's default applies
  }
}
```

Lines that follow each other chain, as SwiftUI modifiers do, so a short insert fits on one line: `User.insert { .id(1).email("ada@example.com") }`. Any other line chains with the dot line after it too, so declare a value before the block rather than inside it:

```swift
let upper = name.uppercased()
User.insert {
  .id(1)
  .name(upper)   // a `let upper = …` just above this line would read as `….name(upper)`
}
```

To insert many rows in one statement, pass a sequence and set the columns from each element. Every row must set the same columns:

```swift
let insertAll = User.insert(users) { user in
  .id(user.id)
  .email(user.email)
  .notes(user.notes)
}
```

`insert(mode: .orIgnore) { … }` and `insert(users, mode: .orReplace) { … }` choose a conflict mode, and `User.insertDefaultValues()` inserts a row of defaults. It has no `onConflict` methods, since SQLite doesn't allow an upsert after `DEFAULT VALUES`. An insert takes values, not columns or expressions, since it has no row to read them from: `.name(User.email)` in an insert is a compile error.

### Update

An update uses the same block. Its values can also be columns or expressions, read from the row being updated, and a column left out keeps its value:

```swift
let update = User.update(where: User.age > 18) {
  .name(User.name.upper())
  .active(true)
  if let note {
    .notes(note)
  }
}
```

The condition is a single expression, as in `delete(where:)`. `User.update { … }` without one updates every row, and `update(where: …, mode: .orIgnore) { … }` chooses a conflict mode. Values that read a column name it in full, `User.name.upper()`: only the line's column takes the leading dot.

To build values from the row as it was, take `old`, the row before the update:

```swift
let tidy = User.update(where: User.id == 1) { old in
  .name(old.name.upper())
  .notes(old.notes.coalesce(with: old.email))
}
```

`old.name` renders as `User.name` does, so the two can be mixed. Every line reads the old row, even after an earlier line sets the same column, as in SQL: `.name(old.email)` followed by `.email(old.name)` swaps the two columns. A name that isn't a column, such as `old.nmae`, reports `not a column of this table`. `$0` works too, as in `{ .name($0.name.lower()) }`.

To store `NULL` in an optional column, pass nil or an optional:

```swift
let clear = User.update(where: User.id == 1) {
  .notes(nil)
}
```

Setting a `NOT NULL` column to nil is a compile error. So is a value of the wrong type, which reports the column and its type, such as `'name' is a column of type String`, and a column of another table, such as `.title("x")` in a `User.insert`.

A `Double` that is infinite is bound as infinity. `renderInline`, which has no way to write it as a literal, writes `9e999` or `-9e999`, which SQLite reads as infinity. NaN makes rendering throw, since SQLite would store it as `NULL`, bound or not.

A `Date` must be in years 1 to 9999, which `Date.distantPast` and `Date.distantFuture` are. Outside them the text it's stored as wouldn't sort, so rendering throws `SQLRenderError.dateOutOfRange`, as it does for a NaN or infinite date. One cause is a timestamp in milliseconds passed as seconds: divide it by 1000.

A `Date` before 15 October 1582 is written in the Julian calendar, as Foundation writes it, and SQLite's date functions read text as Gregorian. Such dates still read back and sort correctly, but `julianday()` and other date functions are up to 10 days off for them: 2 days for `Date.distantPast`.

Some mistakes depend on values, so the types can't catch them. Rendering an insert, update or upsert throws `SQLRenderError` on these, and the caller decides what to do:

- a block with every line skipped by its `if`s
- an insert of no rows, from an empty sequence
- a multi-row insert whose rows set different columns
- a column set twice
- a value that reads another table or alias, such as `.name(Post.title)` in an update of `users`

SQLite would accept the first and the column set twice silently, and reject the rest only when it runs the statement. An update with only optional values, for example, has nothing to do when they are all nil:

```swift
let update = User.update(where: User.id == 1) {
  if let nickname { .name(nickname) }
  if let bio { .notes(bio) }
}
do {
  let statement = try SQLRenderer().render(update)
  // prepare statement.sql and bind statement.arguments
} catch SQLRenderError.noColumnSet {
  // nothing to update
}
```

### Delete

```swift
let delete = User.delete(where: User.active == false)
```

### Upsert

`onConflictDoNothing()` skips a row that conflicts, and `onConflictDoNothing(columns: .email)` names the conflict target: one or more of the table's columns, with a leading dot, never an empty list. `onConflictUpdate` updates the existing row instead, with the same block as `update`. To read the rows involved, the block takes two parameters: `old`, the row already in the table, and `excluded`, the row the insert tried to write:

```swift
let upsert = User
  .insert {
    .id(1)
    .email("biao@example.com")
    .name("Biao")
  }
  .onConflictUpdate(columns: .id) { old, excluded in   // the conflict target: this table's columns
    .name(excluded.name)                             // the value the insert tried to write
    .notes(old.notes.coalesce(with: excluded.email))
  }
```

`excluded.name` renders as SQLite's `excluded."name"`, and `old.name` as `User.name` does. A block takes both parameters or none, so write `_` for one it doesn't use: `{ _, excluded in … }`. `excluded` exists only in this block, so reading it in an `update` doesn't compile, and like `old` it has only the table's columns.

## Rendering

`SQLRenderer` is the current SQL backend.

```swift
let renderer = SQLRenderer()

try renderer.render(query)             // an SQLStatement: SQL with ? and the values to bind
try renderer.render(insert)            // or render(.insert(insert)), as a DMLStatement
try renderer.render(User.name.upper()) // a column or expression on its own: UPPER("users"."name")
try renderer.renderInline(update)      // a String, with the values written in as literals
try renderer.renderCreateTable(User.schema)
try renderer.render(.dropTable(name: "users", ifExists: true))
renderer.renderDropTable(name: "users") // can't fail, so no try
```

Queries, inserts, updates and deletes render as an `SQLStatement`. Prepare its `sql` and bind each of its `arguments` to the `?` in the same position, such as with `sqlite3_bind_int64` for `.integer`. A value never becomes part of the SQL, so text needs no escaping and keeps a NUL character, and the SQL is the same for any values, so one prepared statement can be reused. An argument is one of SQLite's own kinds of value: a `Bool` is already `0` or `1`, and a `Date` is already ISO 8601 text with milliseconds, in UTC, as `renderInline` writes it.

SQLite allows at most 32,766 values in one statement by default, so `render` throws `SQLRenderError.tooManyParameters` on more, such as a multi-row insert of thousands of rows. `SQLRenderer(maximumParameterCount:)` sets another limit. DDL takes no placeholders in SQLite, so `renderCreateTable` and `render` of a `DDLStatement` return a `String`, with defaults written in.

Rendering throws `SQLRenderError` when a statement's values make it invalid, such as NaN, a date out of range, division by 0, a negative `LIMIT` or a block whose lines were all skipped: see [Update](#update). `renderDropTable`, `renderDropIndex`, `renderCreateIndex` and `render` of an `insertDefaultValues()` statement can't fail, so they don't throw. A statement only the internal API or a hand-written schema can get wrong, such as a `CREATE TABLE` with no columns or a name with a NUL character, still stops the app. `@Schema` reports a NUL in the names it is given. `renderInline` writes text with a NUL as `CAST(X'…' AS TEXT)`, since SQLite would read the SQL only up to it.

The current renderer is SQLite-focused:

- `renderInline` writes booleans as `TRUE` / `FALSE`, and `render` binds them as `1` / `0`
- SQLite column types are used for schema output
- SQLite-specific insert and upsert forms are supported

### Long and nested expressions

`&&` and `||` chains and the lines of condition blocks are paired up, so four render as `((a AND b) AND (c AND d))`. The result and the order of the arguments are the same, and 10,000 conditions nest only 14 levels, which SQLite accepts on old and new systems. The exception is a `HAVING` of more than about 1,000 lines that test only grouped columns: SQLite moves those into `WHERE` one by one and runs out of depth, so write them in `WHERE` yourself.

Other nesting can't be regrouped, such as `+` in a loop, a function of a function, or `&&` mixed with `||` level after level. Past 200 levels `render` throws `SQLRenderError.tooDeeplyNested`. SQLite itself fails sooner on older systems: at about 30 to 90 levels on iOS 17 and 18.

## Supported SQL

What the library can write today, against SQLite's syntax:

| Area | Covered | Not covered |
|---|---|---|
| `SELECT` | `SELECT`, `SELECT DISTINCT`, `*`, columns and expressions | column aliases (`AS`), `table.*`, a query with no `FROM` |
| `FROM` and joins | one table, table aliases, `INNER JOIN`, `LEFT JOIN`, self-joins | `RIGHT`, `FULL`, `CROSS` and `NATURAL` joins, `USING`, subqueries |
| Other clauses | `WHERE`, `GROUP BY`, `HAVING`, `ORDER BY` with `ASC` or `DESC`, `LIMIT` with `OFFSET` | `NULLS FIRST` and `NULLS LAST`, `COLLATE`, `WINDOW` |
| Combined queries | | `UNION`, `INTERSECT`, `EXCEPT`, `WITH` |
| Conditions | `=`, `<>`, `<`, `<=`, `>`, `>=`, `IS`, `IS NOT`, `IS NULL`, `IS NOT NULL`, `IN`, `BETWEEN` and `LIKE` with their `NOT` forms, `AND`, `OR`, `NOT` | `IN (SELECT …)`, `EXISTS`, `GLOB`, `REGEXP`, `MATCH`, `LIKE … ESCAPE` |
| Expressions | `LOWER`, `UPPER`, `LENGTH`, `ABS`, `COALESCE`, `COUNT`, `COUNT(*)`, `SUM`, `AVG`, `MIN`, `MAX`, `+`, `-`, `*`, `/`, `%`, `CAST` of an integer to `REAL` | unary minus, bitwise operators, text joining with `\|\|`, `CASE`, other `CAST`s, `COUNT(DISTINCT …)`, window functions, date and JSON functions |
| `INSERT` | one or many rows, `DEFAULT VALUES`, `OR REPLACE`, `OR IGNORE`, `ON CONFLICT` with `DO NOTHING` or `DO UPDATE SET` | `INSERT … SELECT`, `OR ABORT`, `OR FAIL`, `OR ROLLBACK`, `WHERE` in an upsert, `RETURNING` |
| `UPDATE` | `SET` from values and the old row, `WHERE`, every `OR` mode | `UPDATE … FROM`, `RETURNING` |
| `DELETE` | `WHERE` | `RETURNING` |
| Tables | `CREATE TABLE` with `IF NOT EXISTS`, `NOT NULL`, `UNIQUE`, `DEFAULT`, single or composite `PRIMARY KEY`, `AUTOINCREMENT`, and `REFERENCES` with `ON DELETE` and `ON UPDATE`, `DROP TABLE` | foreign keys of several columns, `DEFERRABLE`, `CHECK`, generated columns, `STRICT`, `WITHOUT ROWID`, temporary tables |
| `ALTER TABLE` | `RENAME TO`, `RENAME COLUMN`, `ADD COLUMN` | `DROP COLUMN` |
| Indexes | `CREATE INDEX` on columns, with `UNIQUE` and `IF NOT EXISTS`, `DROP INDEX` | partial indexes, indexes on expressions, `ASC` or `DESC` columns |
| Everything else | | transactions, views, triggers, virtual tables, `PRAGMA` |

## Stability and Limitations

0.1.0 is the first release. Before 1.0, any release can change the API. That
includes a new case in `SQLValue`, `SQLStatement.Argument` or `SQLRenderError`,
so give a `switch` over one of them a `default`. See [CHANGELOG.md](CHANGELOG.md)
for what changed in each release.

This is still an intentionally narrow DSL. Some notable gaps today:

- no execution layer or database adapter
- no migrations or schema diffing
- SQL that isn't covered yet, such as subqueries, `CASE` and `RETURNING`: see [Supported SQL](#supported-sql)
- no dialect abstraction beyond the current SQLite renderer

### Roadmap

The project stays a SQL AST and renderer for SQLite: it writes SQL, and your app runs it.

To decide later:

- migrations and schema diffs
- database operations, such as running statements and reading results
- `RETURNING`, which is most useful once results can be read

Not planned for the next milestone:

- `CHECK` constraints
- subqueries
- other SQL dialects

## Development

### Package Layout

- [Sources/SQLucid](Sources/SQLucid): public DSL, the internal AST, schema model, and SQLite renderer
- [Sources/SQLucidMacrosPlugin](Sources/SQLucidMacrosPlugin): macro expansion implementation
- [Tests/SQLucidTests](Tests/SQLucidTests): API, rendering, precondition and SQLite execution tests
- [Tests/SQLucidMacrosPluginTests](Tests/SQLucidMacrosPluginTests): macro expansion tests
- [CompileFailures](CompileFailures): code that must not compile, checked by [Scripts/check-compile-failures.sh](Scripts/check-compile-failures.sh)

### Design

The package is layered around a small compiler-like pipeline:

```text
@Schema model types and SQLRepresentable values
    ↓
Column<T> and SQLExpression<Value>
    ↓
Query { … }, insert / update / delete blocks, TableSchema
    ↓
AST (internal)
    ↓
SQLRenderer
    ↓
SQLite SQL string
```

The important design rule is that the AST is the source of truth. SQL strings are a rendering target, not the primary representation. The AST is internal: code outside the package builds it only through the typed DSL, so it can't build a statement the types would reject.

### Testing

The project is backed by focused API-shape and SQL rendering tests in [Tests/SQLucidTests](Tests/SQLucidTests), and macro expansion tests in [Tests/SQLucidMacrosPluginTests](Tests/SQLucidMacrosPluginTests). Tests check that rendering throws `SQLRenderError` on mistakes that depend on values, and exit tests that the safety nets for the internal API stop, with their message. Execution tests prepare the rendered SQL on SQLite and bind its arguments, as an app would.

Run the suite with:

```bash
swift test
```

Code that must not compile, such as a value of the wrong type or a clause out of order, lives in [CompileFailures](CompileFailures), since a test target can't contain it. Check it with:

```bash
Scripts/check-compile-failures.sh
```

## References

- [Docs/Columns.md](Docs/Columns.md): every `@Column` option, custom types and foreign keys
- [CHANGELOG.md](CHANGELOG.md)
- [SQLite's SQL syntax](https://www.sqlite.org/lang.html) and [datatypes](https://www.sqlite.org/datatype3.html)
- [SQLite's quirks](https://www.sqlite.org/quirks.html), including double-quoted strings
- [SQLite's limits](https://www.sqlite.org/limits.html)
- [Swift macros](https://docs.swift.org/swift-book/documentation/the-swift-programming-language/macros/)
- [swift-syntax](https://github.com/swiftlang/swift-syntax)

## License

Copyright 2026 Biao Luo

Licensed under the [Apache License, Version 2.0](LICENSE).
