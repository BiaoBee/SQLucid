//
//  SchemaMacro.swift
//  SQLucid
//
//  Created by Biao Luo on 23/04/2026.
//

/// Makes a struct describe a table, from its `@Column` properties.
///
/// ```swift
/// @Schema(name: "users")
/// struct User {
///   @Column(.primaryKey) let id: Int
///   @Column let name: String
/// }
/// ```
///
/// It generates a typed column for each property, such as `User.name`, the table's `schema`,
/// `User.as("u")` for an alias, a `Values` type for the `.name(…)` lines of writes, with
/// `InsertValues` and `UpdateValues` aliases for inserts and updates, a `Columns`
/// type for naming columns with a leading dot, as in `User.index(name: "users_name", columns:
/// .name)`, and conformances to `SQLTable` and `SQLWritableTable`.
///
/// `name:` is the table name, which is otherwise the type's name in lowercase. `primaryKey:` takes
/// SQL column names for a composite key, in place of `.primaryKey` on a column, and
/// `ifNotExists:` makes `CREATE TABLE` skip a table that already exists.
@attached(member, names: arbitrary)
@attached(extension, conformances: SQLTable, SQLWritableTable)
public macro Schema(
  name: String? = nil,
  primaryKey: [String] = [],
  ifNotExists: Bool = false
) = #externalMacro(module: "SQLucidMacrosPlugin", type: "SchemaMacro")
