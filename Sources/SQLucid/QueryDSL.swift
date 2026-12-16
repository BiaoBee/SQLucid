//
//  QueryDSL.swift
//  SQLucid
//

// MARK: - Clauses

/// The columns and expressions a query returns. `SELECT(*)` returns every column.
public struct SELECT: Sendable {
  let items: [Expression]

  public init(@SelectItemBuilder _ content: () -> [AnySQLExpression]) {
    self.items = content().map(\.node)
  }

  /// Selects every column: `SELECT(*)`.
  public init(_ star: (SQLStar, SQLStar) -> SQLStar) {
    self.items = []
  }
}

/// The columns and expressions a query returns, with each distinct row returned once:
/// `SELECT_DISTINCT { User.name }`. `NULL`s count as equal. It compares whole rows, not only the
/// first column.
// swift-format-ignore: TypeNamesShouldBeCapitalized
public struct SELECT_DISTINCT: Sendable {
  let items: [Expression]

  public init(@SelectItemBuilder _ content: () -> [AnySQLExpression]) {
    self.items = content().map(\.node)
  }

  /// Selects every column: `SELECT_DISTINCT(*)`.
  public init(_ star: (SQLStar, SQLStar) -> SQLStar) {
    self.items = []
  }
}

/// The table a query reads from: a `@Schema` type, such as `FROM(User.self)`, or an alias, such
/// as `FROM(User.as("u"))`.
public struct FROM: Sendable {
  let source: TableSource

  public init<T: SQLTable>(_ table: T.Type) {
    self.source = TableSource(schema: T.schema)
  }

  public init(_ alias: some SQLTableAlias) {
    self.source = alias.tableSource
  }
}

/// An inner join, with its condition in the trailing block: `JOIN(Post.self) { … }`. Its lines
/// can't use `if`, `switch` or `for`, so the join always has its `ON`.
public struct JOIN: Sendable {
  let clause: JoinClause

  public init<T: SQLTable>(
    _ table: T.Type, @JoinConditionBuilder on condition: () -> JoinConditionBuilder.Conditions
  ) {
    self.clause = JoinClause(
      kind: .inner, source: TableSource(schema: T.schema), on: joinCondition(condition))
  }

  public init(
    _ alias: some SQLTableAlias,
    @JoinConditionBuilder on condition: () -> JoinConditionBuilder.Conditions
  ) {
    self.clause = JoinClause(
      kind: .inner, source: alias.tableSource, on: joinCondition(condition))
  }
}

/// A left join, with its condition in the trailing block: `LEFT_JOIN(Post.self) { … }`. Its lines
/// can't use `if`, `switch` or `for`, so the join always has its `ON`.
// swift-format-ignore: TypeNamesShouldBeCapitalized
public struct LEFT_JOIN: Sendable {
  let clause: JoinClause

  public init<T: SQLTable>(
    _ table: T.Type, @JoinConditionBuilder on condition: () -> JoinConditionBuilder.Conditions
  ) {
    self.clause = JoinClause(
      kind: .left, source: TableSource(schema: T.schema), on: joinCondition(condition))
  }

  public init(
    _ alias: some SQLTableAlias,
    @JoinConditionBuilder on condition: () -> JoinConditionBuilder.Conditions
  ) {
    self.clause = JoinClause(
      kind: .left, source: alias.tableSource, on: joinCondition(condition))
  }
}

/// The `ON` of a join: its lines joined with `AND`.
private func joinCondition(_ content: () -> JoinConditionBuilder.Conditions) -> Expression {
  content().joined
}

/// Filters the rows. Its lines are joined with `AND`, and if every line is skipped by an `if` or
/// `for`, the clause is left out: there is nothing to filter by.
public struct WHERE: Sendable {
  let condition: Expression?

  public init(@PredicateBuilder _ content: () -> PredicateBuilder.Conditions) {
    self.condition = content().joined(by: .and)
  }
}

/// Makes one row of all the rows that have the same values for its lines, which are columns or
/// expressions: `GROUP_BY { User.name }`. Functions such as `COUNT(*)` then work on each group.
// swift-format-ignore: TypeNamesShouldBeCapitalized
public struct GROUP_BY: Sendable {
  let groupings: [Expression]

  public init(@GroupingBuilder _ content: () -> [AnySQLExpression]) {
    self.groupings = content().map(\.node)
  }
}

/// Filters the groups of a `GROUP_BY`, as `WHERE` filters rows: `HAVING { COUNT(*) > 1 }`. Its
/// lines are joined with `AND`, and if every line is skipped by an `if` or `for`, the clause is
/// left out.
public struct HAVING: Sendable {
  let condition: Expression?

  public init(@PredicateBuilder _ content: () -> PredicateBuilder.Conditions) {
    self.condition = content().joined(by: .and)
  }
}

/// Sorts the rows by its lines, the first line first: `ORDER_BY { User.name.ascending() }`. Lines
/// can use `if`, `switch` and `for`, and if every line is skipped, the clause is left out.
// swift-format-ignore: TypeNamesShouldBeCapitalized
public struct ORDER_BY: Sendable {
  let orderings: [SQLOrdering]

  public init(@OrderingBuilder _ content: () -> [SQLOrdering]) {
    self.orderings = content()
  }
}

/// Returns at most this many rows, after skipping `offset` of them: `LIMIT(20, offset: 40)`. Use it
/// with `ORDER_BY`, since SQL doesn't promise which rows come first without one. Rendering throws
/// `SQLRenderError.negativeRowCount` if either is negative.
public struct LIMIT: Sendable {
  let clause: LimitClause

  public init(_ count: Int, offset: Int? = nil) {
    self.clause = LimitClause(count: count, offset: offset)
  }
}

/// Conditions joined with `OR`, inside a `WHERE`, `HAVING`, `JOIN` or another group. If every line is
/// skipped by an `if` or `for`, the group is `FALSE`, as SQLite treats an empty `IN ()`: no
/// alternative matches.
public struct OR: Sendable {
  let condition: Expression

  public init(@PredicateBuilder _ content: () -> PredicateBuilder.Conditions) {
    self.condition = content().joined(by: .or) ?? .literal(.boolean(false))
  }
}

/// Negates its conditions, joined with `AND`. If every line is skipped by an `if` or `for`, the
/// group is `FALSE`: the lines left are true when there are none, as in a `WHERE`, and `NOT`
/// negates that. To make the whole group optional, put the `if` outside it.
public struct NOT: Sendable {
  let condition: Expression

  public init(@PredicateBuilder _ content: () -> PredicateBuilder.Conditions) {
    self.condition = content().joined(by: .and).map(Expression.not) ?? .literal(.boolean(false))
  }
}

// MARK: - Builders

/// Collects the lines of a `SELECT { … }` or `SELECT_DISTINCT { … }` block.
@resultBuilder
public enum SelectItemBuilder {
  public static func buildExpression(_ item: some Selectable) -> [AnySQLExpression] {
    [item.sqlExpression]
  }

  public static func buildPartialBlock(first: [AnySQLExpression]) -> [AnySQLExpression] {
    first
  }

  public static func buildPartialBlock(
    accumulated: [AnySQLExpression], next: [AnySQLExpression]
  ) -> [AnySQLExpression] {
    accumulated + next
  }

  @available(
    *, unavailable,
    message: "SELECT blocks can't use if, switch or for: every query must select the same columns"
  )
  public static func buildOptional(_ component: [AnySQLExpression]?) -> [AnySQLExpression] {
    []
  }

  @available(
    *, unavailable,
    message: "SELECT blocks can't use if, switch or for: every query must select the same columns"
  )
  public static func buildEither(first component: [AnySQLExpression]) -> [AnySQLExpression] {
    []
  }

  @available(
    *, unavailable,
    message: "SELECT blocks can't use if, switch or for: every query must select the same columns"
  )
  public static func buildEither(second component: [AnySQLExpression]) -> [AnySQLExpression] {
    []
  }

  @available(
    *, unavailable,
    message: "SELECT blocks can't use if, switch or for: every query must select the same columns"
  )
  public static func buildArray(_ components: [[AnySQLExpression]]) -> [AnySQLExpression] {
    []
  }

  @available(
    *, unavailable,
    message: "SELECT needs at least one column: write SELECT(*) to select every column"
  )
  public static func buildBlock() -> [AnySQLExpression] {
    []
  }
}

/// Collects the conditions of a `WHERE`, `HAVING`, `OR` or `NOT` block, one per line. Lines can use
/// `if`, `if let`, `switch` and `for`. A join block has `JoinConditionBuilder`, which can't.
@resultBuilder
public enum PredicateBuilder {
  /// The conditions of a block. Its contents are internal to this library.
  public struct Conditions: Sendable {
    let nodes: [Expression]

    init(_ nodes: [Expression]) {
      self.nodes = nodes
    }

    enum Connective {
      case and
      case or
    }

    /// The conditions joined in order, paired up as `Expression.and` does, or nil when there are none.
    func joined(by connective: Connective) -> Expression? {
      guard let first = nodes.first else {
        return nil
      }

      return nodes.dropFirst().reduce(first) { partial, node in
        switch connective {
        case .and: .and(partial, node)
        case .or: .or(partial, node)
        }
      }
    }
  }

  public static func buildExpression(_ condition: some SQLOperand<Bool>) -> Conditions {
    Conditions([condition.node])
  }

  @available(
    *, unavailable,
    message: "only conditions go here: compare the value, such as 'column == value'"
  )
  public static func buildExpression<Value>(_ value: some SQLOperand<Value>) -> Conditions {
    Conditions([])
  }

  public static func buildExpression(_ group: OR) -> Conditions {
    Conditions([group.condition])
  }

  public static func buildExpression(_ group: NOT) -> Conditions {
    Conditions([group.condition])
  }

  public static func buildPartialBlock(first: Conditions) -> Conditions {
    first
  }

  public static func buildPartialBlock(accumulated: Conditions, next: Conditions) -> Conditions {
    Conditions(accumulated.nodes + next.nodes)
  }

  public static func buildOptional(_ component: Conditions?) -> Conditions {
    component ?? Conditions([])
  }

  public static func buildEither(first component: Conditions) -> Conditions {
    component
  }

  public static func buildEither(second component: Conditions) -> Conditions {
    component
  }

  public static func buildArray(_ components: [Conditions]) -> Conditions {
    Conditions(components.flatMap(\.nodes))
  }

  public static func buildLimitedAvailability(_ component: Conditions) -> Conditions {
    component
  }

  @available(*, unavailable, message: "a condition block needs at least one condition")
  public static func buildBlock() -> Conditions {
    Conditions([])
  }
}

/// Collects the conditions of a `JOIN` or `LEFT_JOIN` block, one per line, joined with `AND`. As
/// in `WHERE`, a line can be an `OR { }` or `NOT { }` group, but the lines can't use `if`,
/// `switch` or `for`: a join whose lines were all skipped would have no `ON`, and pair every row
/// with every row. An optional condition goes in `WHERE`, or inside an `OR` or `NOT` group.
@resultBuilder
public enum JoinConditionBuilder {
  /// The conditions of a join block: at least one, so the join always has its `ON`. Its contents
  /// are internal to this library.
  public struct Conditions: Sendable {
    let first: Expression
    let rest: [Expression]

    /// The conditions joined with `AND`, in order.
    var joined: Expression {
      rest.reduce(first) { partial, node in .and(partial, node) }
    }
  }

  public static func buildExpression(_ condition: some SQLOperand<Bool>) -> Conditions {
    Conditions(first: condition.node, rest: [])
  }

  @available(
    *, unavailable,
    message: "only conditions go here: compare the value, such as 'column == value'"
  )
  public static func buildExpression<Value>(_ value: some SQLOperand<Value>) -> Conditions {
    fatalError()
  }

  public static func buildExpression(_ group: OR) -> Conditions {
    Conditions(first: group.condition, rest: [])
  }

  public static func buildExpression(_ group: NOT) -> Conditions {
    Conditions(first: group.condition, rest: [])
  }

  public static func buildPartialBlock(first: Conditions) -> Conditions {
    first
  }

  public static func buildPartialBlock(accumulated: Conditions, next: Conditions) -> Conditions {
    Conditions(first: accumulated.first, rest: accumulated.rest + [next.first] + next.rest)
  }

  @available(
    *, unavailable,
    message:
      "JOIN blocks can't use if, switch or for, so the join always has its ON: put optional conditions in WHERE"
  )
  public static func buildOptional(_ component: Conditions?) -> Conditions {
    fatalError()
  }

  @available(
    *, unavailable,
    message:
      "JOIN blocks can't use if, switch or for, so the join always has its ON: put optional conditions in WHERE"
  )
  public static func buildEither(first component: Conditions) -> Conditions {
    fatalError()
  }

  @available(
    *, unavailable,
    message:
      "JOIN blocks can't use if, switch or for, so the join always has its ON: put optional conditions in WHERE"
  )
  public static func buildEither(second component: Conditions) -> Conditions {
    fatalError()
  }

  @available(
    *, unavailable,
    message:
      "JOIN blocks can't use if, switch or for, so the join always has its ON: put optional conditions in WHERE"
  )
  public static func buildArray(_ components: [Conditions]) -> Conditions {
    fatalError()
  }

  @available(*, unavailable, message: "a condition block needs at least one condition")
  public static func buildBlock() -> Conditions {
    fatalError()
  }
}

/// Collects the lines of a `GROUP_BY { … }` block. They can't use `if`, `switch` or `for`: skipping
/// one would change what each row of the result stands for.
@resultBuilder
public enum GroupingBuilder {
  public static func buildExpression<Value>(_ item: some SQLOperand<Value>) -> [AnySQLExpression] {
    [item.sqlExpression]
  }

  public static func buildPartialBlock(first: [AnySQLExpression]) -> [AnySQLExpression] {
    first
  }

  public static func buildPartialBlock(
    accumulated: [AnySQLExpression], next: [AnySQLExpression]
  ) -> [AnySQLExpression] {
    accumulated + next
  }

  @available(
    *, unavailable,
    message: "GROUP_BY blocks can't use if, switch or for: every query must group the same way"
  )
  public static func buildOptional(_ component: [AnySQLExpression]?) -> [AnySQLExpression] {
    []
  }

  @available(
    *, unavailable,
    message: "GROUP_BY blocks can't use if, switch or for: every query must group the same way"
  )
  public static func buildEither(first component: [AnySQLExpression]) -> [AnySQLExpression] {
    []
  }

  @available(
    *, unavailable,
    message: "GROUP_BY blocks can't use if, switch or for: every query must group the same way"
  )
  public static func buildEither(second component: [AnySQLExpression]) -> [AnySQLExpression] {
    []
  }

  @available(
    *, unavailable,
    message: "GROUP_BY blocks can't use if, switch or for: every query must group the same way"
  )
  public static func buildArray(_ components: [[AnySQLExpression]]) -> [AnySQLExpression] {
    []
  }

  @available(*, unavailable, message: "GROUP_BY needs at least one column or expression")
  public static func buildBlock() -> [AnySQLExpression] {
    []
  }
}

/// Collects the lines of an `ORDER_BY { … }` block, each with its direction. Lines can use `if`,
/// `if let`, `switch` and `for`.
@resultBuilder
public enum OrderingBuilder {
  public static func buildExpression(_ ordering: SQLOrdering) -> [SQLOrdering] {
    [ordering]
  }

  @available(
    *, unavailable,
    message: "ORDER_BY lines need a direction: add '.ascending()' or '.descending()'"
  )
  public static func buildExpression<Value>(_ value: some SQLOperand<Value>) -> [SQLOrdering] {
    []
  }

  public static func buildPartialBlock(first: [SQLOrdering]) -> [SQLOrdering] {
    first
  }

  public static func buildPartialBlock(
    accumulated: [SQLOrdering], next: [SQLOrdering]
  ) -> [SQLOrdering] {
    accumulated + next
  }

  public static func buildOptional(_ component: [SQLOrdering]?) -> [SQLOrdering] {
    component ?? []
  }

  public static func buildEither(first component: [SQLOrdering]) -> [SQLOrdering] {
    component
  }

  public static func buildEither(second component: [SQLOrdering]) -> [SQLOrdering] {
    component
  }

  public static func buildArray(_ components: [[SQLOrdering]]) -> [SQLOrdering] {
    components.flatMap { $0 }
  }

  public static func buildLimitedAvailability(_ component: [SQLOrdering]) -> [SQLOrdering] {
    component
  }

  @available(
    *, unavailable,
    message: "ORDER_BY needs at least one line, such as 'column.ascending()'"
  )
  public static func buildBlock() -> [SQLOrdering] {
    []
  }
}

/// Collects the clauses of `Query { … }` and checks their order: `SELECT` or `SELECT_DISTINCT`,
/// `FROM`, any number of `JOIN` and `LEFT_JOIN`, then an optional `WHERE`, `GROUP_BY`, `ORDER_BY`
/// and `LIMIT`. A `HAVING` can follow `GROUP_BY`. Each state type marks how far a query has got,
/// and a clause in the wrong place picks an unavailable overload that says where it goes.
@resultBuilder
public enum QueryBuilder {
  /// A query with its `SELECT`, waiting for `FROM`.
  public struct Selected: Sendable {
    let items: [Expression]
    let isDistinct: Bool
  }

  /// A query with its `FROM`, and any joins so far.
  public struct Joined: Sendable {
    let query: Query
  }

  /// A query with its `WHERE`.
  public struct Filtered: Sendable {
    let query: Query
  }

  /// A query with its `GROUP_BY`.
  public struct Grouped: Sendable {
    let query: Query
  }

  /// A query with its `HAVING`.
  public struct GroupFiltered: Sendable {
    let query: Query
  }

  /// A query with its `ORDER_BY`.
  public struct Ordered: Sendable {
    let query: Query
  }

  /// A query with its `LIMIT`.
  public struct Limited: Sendable {
    let query: Query
  }

  // Valid order

  public static func buildPartialBlock(first: SELECT) -> Selected {
    Selected(items: first.items, isDistinct: false)
  }

  public static func buildPartialBlock(first: SELECT_DISTINCT) -> Selected {
    Selected(items: first.items, isDistinct: true)
  }

  public static func buildPartialBlock(accumulated: Selected, next: FROM) -> Joined {
    Joined(
      query: Query(from: next.source, selectedItems: accumulated.items)
        .distinct(accumulated.isDistinct))
  }

  public static func buildPartialBlock(accumulated: Joined, next: JOIN) -> Joined {
    Joined(query: accumulated.query.adding(next.clause))
  }

  public static func buildPartialBlock(accumulated: Joined, next: LEFT_JOIN) -> Joined {
    Joined(query: accumulated.query.adding(next.clause))
  }

  public static func buildPartialBlock(accumulated: Joined, next: WHERE) -> Filtered {
    Filtered(query: accumulated.query.filtered(by: next.condition))
  }

  public static func buildPartialBlock(accumulated: Joined, next: GROUP_BY) -> Grouped {
    Grouped(query: accumulated.query.grouped(by: next.groupings))
  }

  public static func buildPartialBlock(accumulated: Filtered, next: GROUP_BY) -> Grouped {
    Grouped(query: accumulated.query.grouped(by: next.groupings))
  }

  public static func buildPartialBlock(accumulated: Grouped, next: HAVING) -> GroupFiltered {
    GroupFiltered(query: accumulated.query.having(next.condition))
  }

  public static func buildPartialBlock(accumulated: Joined, next: ORDER_BY) -> Ordered {
    Ordered(query: accumulated.query.ordered(by: next.orderings))
  }

  public static func buildPartialBlock(accumulated: Filtered, next: ORDER_BY) -> Ordered {
    Ordered(query: accumulated.query.ordered(by: next.orderings))
  }

  public static func buildPartialBlock(accumulated: Grouped, next: ORDER_BY) -> Ordered {
    Ordered(query: accumulated.query.ordered(by: next.orderings))
  }

  public static func buildPartialBlock(accumulated: GroupFiltered, next: ORDER_BY) -> Ordered {
    Ordered(query: accumulated.query.ordered(by: next.orderings))
  }

  public static func buildPartialBlock(accumulated: Joined, next: LIMIT) -> Limited {
    Limited(query: accumulated.query.limited(to: next.clause))
  }

  public static func buildPartialBlock(accumulated: Filtered, next: LIMIT) -> Limited {
    Limited(query: accumulated.query.limited(to: next.clause))
  }

  public static func buildPartialBlock(accumulated: Grouped, next: LIMIT) -> Limited {
    Limited(query: accumulated.query.limited(to: next.clause))
  }

  public static func buildPartialBlock(accumulated: GroupFiltered, next: LIMIT) -> Limited {
    Limited(query: accumulated.query.limited(to: next.clause))
  }

  public static func buildPartialBlock(accumulated: Ordered, next: LIMIT) -> Limited {
    Limited(query: accumulated.query.limited(to: next.clause))
  }

  public static func buildFinalResult(_ component: Joined) -> Query {
    component.query
  }

  public static func buildFinalResult(_ component: Filtered) -> Query {
    component.query
  }

  public static func buildFinalResult(_ component: Grouped) -> Query {
    component.query
  }

  public static func buildFinalResult(_ component: GroupFiltered) -> Query {
    component.query
  }

  public static func buildFinalResult(_ component: Ordered) -> Query {
    component.query
  }

  public static func buildFinalResult(_ component: Limited) -> Query {
    component.query
  }

  // Clauses out of place

  // A misplaced clause leaves the state as it was, so the clauses after it are still checked
  // against the right state, and one mistake reports one error.

  @available(*, unavailable, message: "a query starts with SELECT")
  public static func buildPartialBlock<Clause>(first: Clause) -> Joined {
    fatalError()
  }

  @available(*, unavailable, message: "SELECT comes first, and only once")
  public static func buildPartialBlock<State>(accumulated: State, next: SELECT) -> State {
    fatalError()
  }

  @available(*, unavailable, message: "SELECT_DISTINCT comes first, and only once")
  public static func buildPartialBlock<State>(accumulated: State, next: SELECT_DISTINCT) -> State {
    fatalError()
  }

  @available(*, unavailable, message: "FROM comes right after SELECT, and only once")
  public static func buildPartialBlock<State>(accumulated: State, next: FROM) -> State {
    fatalError()
  }

  @available(*, unavailable, message: "JOIN comes after FROM and before WHERE")
  public static func buildPartialBlock<State>(accumulated: State, next: JOIN) -> State {
    fatalError()
  }

  @available(*, unavailable, message: "LEFT_JOIN comes after FROM and before WHERE")
  public static func buildPartialBlock<State>(accumulated: State, next: LEFT_JOIN) -> State {
    fatalError()
  }

  @available(*, unavailable, message: "WHERE comes right after FROM and any JOIN, and only once")
  public static func buildPartialBlock<State>(accumulated: State, next: WHERE) -> State {
    fatalError()
  }

  @available(
    *, unavailable,
    message: "GROUP_BY comes after FROM, any JOIN and WHERE, before ORDER_BY, and only once"
  )
  public static func buildPartialBlock<State>(accumulated: State, next: GROUP_BY) -> State {
    fatalError()
  }

  @available(*, unavailable, message: "HAVING comes right after GROUP_BY, and only once")
  public static func buildPartialBlock<State>(accumulated: State, next: HAVING) -> State {
    fatalError()
  }

  @available(*, unavailable, message: "ORDER_BY comes after every clause but LIMIT, and only once")
  public static func buildPartialBlock<State>(accumulated: State, next: ORDER_BY) -> State {
    fatalError()
  }

  @available(*, unavailable, message: "LIMIT comes last, after FROM, and only once")
  public static func buildPartialBlock<State>(accumulated: State, next: LIMIT) -> State {
    fatalError()
  }

  @available(*, unavailable, message: "a query needs a FROM clause after SELECT")
  public static func buildFinalResult(_ component: Selected) -> Query {
    fatalError()
  }

  @available(*, unavailable, message: "a query starts with SELECT")
  public static func buildBlock() -> Query {
    fatalError()
  }

  // Only the unavailable empty block produces a bare `Query`, so this lets its message show.
  public static func buildFinalResult(_ component: Query) -> Query {
    component
  }
}

extension Query {
  /// A query written like SQL:
  ///
  /// ```swift
  /// Query {
  ///   SELECT { User.name }
  ///   FROM(User.self)
  ///   WHERE { User.active == true }
  /// }
  /// ```
  public init(@QueryBuilder _ content: () -> Query) {
    self = content()
  }
}
