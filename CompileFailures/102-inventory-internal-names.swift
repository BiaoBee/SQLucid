// The declarations that are internal to the library can't be reached from outside the
// module. Each line ending in `// error` must report an error on that line.
// expected-error: is inaccessible due to 'internal' protection level

import SQLucid

func becomesInternal(insert: InsertStatement<User>, query: Query) {
  _ = SQLucid.Expression.self  // error
  _ = ColumnReference.self  // error
  _ = ComparisonOperator.self  // error
  _ = ArithmeticOperator.self  // error
  _ = PatternMatchOperator.self  // error
  _ = MembershipOperator.self  // error
  _ = SQLFunctionName.self  // error
  _ = SQLFunctionArgument.self  // error
  _ = SQLFunctionCall.self  // error
  _ = User.name.sqlExpression.node  // error
  _ = User.name.upper().applying  // error
  _ = User.name.selectionExpression  // error
  _ = UpdateStatement(table: User.schema, assignments: [], whereClause: nil)  // error
  _ = DeleteStatement(table: User.schema, whereClause: nil)  // error
  _ = InsertStatement<User>(table: User.schema, columns: [], rows: [])  // error
  _ = insert.rows  // error
  _ = InsertMode.insert.sqlPrefix  // error
  _ = UpdateMode.update.sqlPrefix  // error
  _ = SQLType.text.sqliteTypeName  // error
  _ = query.selecting([User.name])  // error
  _ = query.where(User.active == true)  // error
  _ = query.join(Post.as("p"), on: User.id == Post.userId)  // error
  _ = query.leftJoin(Post.as("p"), on: User.id == Post.userId)  // error
  _ = query.ordered(by: [User.name.ascending()])  // error
  _ = User.name.ascending().node  // error
  _ = SQLOrdering.Direction.self  // error
  _ = query.distinct()  // error
  _ = query.grouped  // error
  _ = query.having  // error
  _ = query.limited  // error
  _ = LimitClause.self  // error
  _ = User.id.foreignKey?.target  // error
  _ = ForeignKeyAction.cascade.sqlToken  // error
  _ = TableSource.self  // error
  _ = User.schema.select()  // error
  _ = User.schema.aliased("u")  // error
  _ = User.as("u").select()  // error
  _ = JoinKind.self  // error
  _ = JoinClause.self  // error
  _ = User.schema.insertDefaultValues()  // error
  _ = User.schema.delete()  // error
  _ = AssignmentBuilder.self  // error
  _ = DMLStatement.Kind.self  // error
  _ = AlterTableOperation.self  // error
  _ = User.name.excluded  // error
}
