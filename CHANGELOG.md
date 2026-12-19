# Changelog

Every release before 1.0 can change the API. Each change that breaks code is listed under **Breaking**.

## 0.1.1 (December 19, 2026)

### Fixed

- GitHub Actions builds and tests on Swift 6.2 and Swift 6.3

## 0.1.0 (December 18, 2026)

The first release.

### Added

- `@Schema` and `@Column` turn a struct into a table, with typed columns, primary keys, `UNIQUE`, defaults, `AUTOINCREMENT` and foreign keys. See [Docs/Columns.md](Docs/Columns.md)
- Column types `Int`, `Int64`, `Double`, `String`, `Bool`, `Date`, `Data`, their optionals, and your own types through `SQLRepresentable`
- Typed expressions, `SQLExpression<Value>`, with comparisons, arithmetic, text functions and aggregates
- Queries written like SQL: `Query { SELECT … FROM … JOIN … WHERE … GROUP_BY … HAVING … ORDER_BY … LIMIT … }`
- Typed writes: `User.insert { .id(1) }`, `User.update(where:) { … }`, `User.delete(where:)` and upserts
- DDL: `CREATE TABLE`, `DROP TABLE`, `CREATE INDEX`, `DROP INDEX` and `ALTER TABLE`
- `SQLRenderer`, which writes SQL for SQLite with every value bound, or inline for logs and tests
- Mistakes the types can catch are compile errors, such as a value of the wrong type or a clause out of order. Mistakes that depend on values make rendering throw `SQLRenderError`
- Works in modules with MainActor default isolation, the default for new Xcode apps

### Requirements

Swift 6.2 or later, and macOS 12, iOS 15, tvOS 15, watchOS 9 or visionOS 1.

### Known limitations

- SQLucid writes SQL and doesn't run it: there is no database connection or result reading
- No migrations, subqueries, `CASE`, `RETURNING` or `CHECK` constraints, and no dialect but SQLite's
- Dates before 15 October 1582 are written in the Julian calendar, so SQLite's date functions are a few days off for them
