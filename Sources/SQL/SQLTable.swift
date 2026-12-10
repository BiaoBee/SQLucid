//
//  SQLTable.swift
//  SQL
//

/// A type that describes a table. `@Schema` adds this conformance and generates `schema`.
public protocol SQLTable {
  static var schema: TableSchema { get }
}

/// A table under an alias, such as `Post.as("p")`. `@Schema` generates a conforming `Aliased`
/// type whose column properties are qualified by the alias, so `post.title` renders
/// `"p"."title"`. Joining a table to itself needs an alias for one side.
public protocol SQLTableAlias: Sendable {
  associatedtype Table: SQLTable

  /// The alias. It isn't named `alias`, so that a table can have a column with that name.
  var sqlAlias: String { get }
}

extension SQLTableAlias {
  var tableSource: TableSource {
    TableSource(schema: Table.schema, alias: sqlAlias)
  }

  /// A query on the aliased table: `SELECT … FROM "posts" AS "p"`.
  public func select(_ items: [any Selectable] = []) -> Query {
    Query(from: tableSource).selecting(items)
  }
}
