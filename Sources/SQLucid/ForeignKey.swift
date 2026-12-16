//
//  ForeignKey.swift
//  SQLucid
//

/// What SQLite does to a row when the row it references is deleted, or its referenced column
/// changes: `@Column(references: User.self, onDelete: .cascade)`.
public enum ForeignKeyAction: Sendable, Equatable {
  /// Rejects the change if the reference is still broken when the statement ends. SQLite does this
  /// when no action is given.
  case noAction
  /// Rejects the change at once.
  case restrict
  /// Deletes the row too, or updates its column to match.
  case cascade
  /// Sets the column to `NULL`, so the column must be optional.
  case setNull
  /// Sets the column to its default, which must itself be in the referenced table, or `NULL`.
  case setDefault

  var sqlToken: String {
    switch self {
    case .noAction: "NO ACTION"
    case .restrict: "RESTRICT"
    case .cascade: "CASCADE"
    case .setNull: "SET NULL"
    case .setDefault: "SET DEFAULT"
    }
  }
}

/// The column of another table, or of the same one, that a column references. Its contents are
/// internal to this library. Make one with `Column.references(_:onDelete:onUpdate:)`.
public struct ForeignKey: Sendable {
  /// The referenced column, looked up only when rendering. Two tables can reference each other, and
  /// reading the other's column while making this one could wait on itself.
  let target: @Sendable () -> any ColumnRepresentable
  let onDelete: ForeignKeyAction?
  let onUpdate: ForeignKeyAction?
}

extension Column {
  /// This column as a foreign key: each value must be in `other`, which must be a primary key or
  /// `UNIQUE`. The two have the same type, though either can be optional. `@Schema` calls this for
  /// `@Column(references:)`.
  ///
  /// `other` is a column of the table itself, not of an alias. A hand-written one needs its
  /// `table:`.
  public func references<Other>(
    _ other: @escaping @Sendable @autoclosure () -> Column<Other>,
    onDelete: ForeignKeyAction? = nil,
    onUpdate: ForeignKeyAction? = nil
  ) -> Column where Other.SQLNonOptional == T.SQLNonOptional {
    var column = self
    column.foreignKey = ForeignKey(target: other, onDelete: onDelete, onUpdate: onUpdate)
    return column
  }
}
