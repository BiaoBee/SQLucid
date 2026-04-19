//
//  Expression.swift
//  SQL
//
//  Created by Biao Luo on 19/04/2026.
//

import Foundation

public enum SQLValue: Sendable, Equatable {
    case integer(Int)
    case double(Double)
    case text(String)
    case boolean(Bool)
    case timestamp(Date)
    case blob(Data)
}

public struct ColumnReference: Sendable, Equatable {
    let tableAlias: String?
    let name: String
}

public enum ComparisonOperator: Sendable, Equatable {
    case equals
    case notEquals
    case lessThan
    case lessThanOrEqual
    case greaterThan
    case greaterThanOrEqual

    public var sqlToken: String {
        switch self {
        case .equals: "="
        case .notEquals: "<>"
        case .lessThan: "<"
        case .lessThanOrEqual: "<="
        case .greaterThan: ">"
        case .greaterThanOrEqual: ">="
        }
    }
}

public enum PatternMatchOperator: Sendable, Equatable {
    case like
    case notLike

    public var sqlToken: String {
        switch self {
        case .like: "LIKE"
        case .notLike: "NOT LIKE"
        }
    }
}

public enum MembershipOperator: Sendable, Equatable {
    case inList
    case notInList

    public var sqlTokens: String {
        switch self {
        case .inList: "IN"
        case .notInList: "NOT IN"
        }
    }
}

public enum SQLFunctionName: String, Sendable, Equatable {
    case lower = "LOWER"
    case upper = "UPPER"
    case length = "LENGTH"
    case abs = "ABS"
    case coalesce = "COALESCE"
    case count = "COUNT"
    case sum = "SUM"
    case avg = "AVG"
    case min = "MIN"
    case max = "MAX"

    public var sqlName: String {
        rawValue
    }
}

public enum SQLFunctionArgument: Sendable, Equatable {
    case expression(Expression)
    case star
}

public struct SQLFunctionCall: Sendable, Equatable {
    let name: SQLFunctionName
    let arguments: [SQLFunctionArgument]
}

public indirect enum Expression: Sendable, Equatable {
    case column(String)
    case qualifiedColumn(ColumnReference)
    case excludedColumn(String)
    case literal(SQLValue)
    case functionCall(SQLFunctionCall)
    case comparison(ComparisonOperator, Expression, Expression)
    case patternMatch(PatternMatchOperator, Expression, Expression)
    case membership(MembershipOperator, Expression, [Expression])
    case between(Expression, lower: Expression, upper: Expression, negated: Bool)
    case isNull(Expression)
    case isNotNull(Expression)
    case not(Expression)
    case and(Expression, Expression)
    case or(Expression, Expression)
}

extension Column {
    public var expression: Expression {
        if let tableAlias {
            return .qualifiedColumn(ColumnReference(tableAlias: tableAlias, name: name))
        }

        return .column(name)
    }
}

extension Expression {
    public func applying(_ name: SQLFunctionName, arguments: [SQLFunctionArgument]) -> Expression {
        .functionCall(SQLFunctionCall(name: name, arguments: arguments))
    }

    public func lower() -> Expression {
        applying(.lower, arguments: [.expression(self)])
    }

    public func upper() -> Expression {
        applying(.upper, arguments: [.expression(self)])
    }

    public func length() -> Expression {
        applying(.length, arguments: [.expression(self)])
    }

    public func abs() -> Expression {
        applying(.abs, arguments: [.expression(self)])
    }

    public func coalesce(with fallback: Expression...) -> Expression {
        applying(.coalesce, arguments: [.expression(self)] + fallback.map(SQLFunctionArgument.expression))
    }

    public func sum() -> Expression {
        applying(.sum, arguments: [.expression(self)])
    }

    public func avg() -> Expression {
        applying(.avg, arguments: [.expression(self)])
    }

    public func min() -> Expression {
        applying(.min, arguments: [.expression(self)])
    }

    public func max() -> Expression {
        applying(.max, arguments: [.expression(self)])
    }

    public func count() -> Expression {
        applying(.count, arguments: [.expression(self)])
    }

    public static func countAll() -> Expression {
        .functionCall(SQLFunctionCall(name: .count, arguments: [.star]))
    }
}

extension Column where T == String {
    public func lower() -> Expression {
        expression.lower()
    }

    public func upper() -> Expression {
        expression.upper()
    }

    public func length() -> Expression {
        expression.length()
    }
}

extension Column {
    public func count() -> Expression {
        expression.count()
    }

    public func sum() -> Expression {
        expression.sum()
    }

    public func avg() -> Expression {
        expression.avg()
    }

    public func min() -> Expression {
        expression.min()
    }

    public func max() -> Expression {
        expression.max()
    }
}

extension Column where T: SignedNumeric {
    public func abs() -> Expression {
        expression.abs()
    }
}

private func makeComparison<T: SQLRepresentable & Sendable>(
    _ lhs: Column<T>,
    _ rhs: T,
    comparison comparisonOperator: ComparisonOperator
) -> Expression {
    .comparison(comparisonOperator, lhs.expression, .literal(T.sqlValue(rhs)))
}

private func makeColumnComparison<T: SQLRepresentable & Sendable>(
    _ lhs: Column<T>,
    _ rhs: Column<T>,
    comparison comparisonOperator: ComparisonOperator
) -> Expression {
    .comparison(comparisonOperator, lhs.expression, rhs.expression)
}

public func == <T: SQLRepresentable & Sendable>(
    lhs: Column<T>,
    rhs: T
) -> Expression {
    makeComparison(lhs, rhs, comparison: .equals)
}

public func != <T: SQLRepresentable & Sendable>(
    lhs: Column<T>,
    rhs: T
) -> Expression {
    makeComparison(lhs, rhs, comparison: .notEquals)
}

public func < <T: SQLRepresentable & Sendable>(
    lhs: Column<T>,
    rhs: T
) -> Expression {
    makeComparison(lhs, rhs, comparison: .lessThan)
}

public func <= <T: SQLRepresentable & Sendable>(
    lhs: Column<T>,
    rhs: T
) -> Expression {
    makeComparison(lhs, rhs, comparison: .lessThanOrEqual)
}

public func > <T: SQLRepresentable & Sendable>(
    lhs: Column<T>,
    rhs: T
) -> Expression {
    makeComparison(lhs, rhs, comparison: .greaterThan)
}

public func >= <T: SQLRepresentable & Sendable>(
    lhs: Column<T>,
    rhs: T
) -> Expression {
    makeComparison(lhs, rhs, comparison: .greaterThanOrEqual)
}

public func == <T: SQLRepresentable & Sendable>(
    lhs: Column<T>,
    rhs: Column<T>
) -> Expression {
    makeColumnComparison(lhs, rhs, comparison: .equals)
}

public func != <T: SQLRepresentable & Sendable>(
    lhs: Column<T>,
    rhs: Column<T>
) -> Expression {
    makeColumnComparison(lhs, rhs, comparison: .notEquals)
}

public func < <T: SQLRepresentable & Sendable>(
    lhs: Column<T>,
    rhs: Column<T>
) -> Expression {
    makeColumnComparison(lhs, rhs, comparison: .lessThan)
}

public func <= <T: SQLRepresentable & Sendable>(
    lhs: Column<T>,
    rhs: Column<T>
) -> Expression {
    makeColumnComparison(lhs, rhs, comparison: .lessThanOrEqual)
}

public func > <T: SQLRepresentable & Sendable>(
    lhs: Column<T>,
    rhs: Column<T>
) -> Expression {
    makeColumnComparison(lhs, rhs, comparison: .greaterThan)
}

public func >= <T: SQLRepresentable & Sendable>(
    lhs: Column<T>,
    rhs: Column<T>
) -> Expression {
    makeColumnComparison(lhs, rhs, comparison: .greaterThanOrEqual)
}

extension Column {
    public var isNull: Expression {
        .isNull(expression)
    }

    public var isNotNull: Expression {
        .isNotNull(expression)
    }

    public func isIn(_ values: [T]) -> Expression {
        .membership(.inList, expression, values.map { .literal(T.sqlValue($0)) })
    }

    public func isNotIn(_ values: [T]) -> Expression {
        .membership(.notInList, expression, values.map { .literal(T.sqlValue($0)) })
    }

    public func between(_ lower: T, _ upper: T) -> Expression {
        .between(
            expression,
            lower: .literal(T.sqlValue(lower)),
            upper: .literal(T.sqlValue(upper)),
            negated: false
        )
    }
}

extension Column where T == String {
    public func like(_ pattern: String) -> Expression {
        .patternMatch(.like, expression, .literal(String.sqlValue(pattern)))
    }

    public func notLike(_ pattern: String) -> Expression {
        .patternMatch(.notLike, expression, .literal(String.sqlValue(pattern)))
    }
}

public prefix func ! (expression: Expression) -> Expression {
    .not(expression)
}

public func && (lhs: Expression, rhs: Expression) -> Expression {
    .and(lhs, rhs)
}

public func || (lhs: Expression, rhs: Expression) -> Expression {
    .or(lhs, rhs)
}
