//
//  SQLRepresentable.swift
//  SQL
//
//  Created by Biao Luo on 18/04/2026.
//

import Foundation

public enum SQLType: Sendable {
    case integer
    case double
    case text
    case boolean
    case timestamp
    case blob
}

extension SQLType {
    public var sqliteTypeName: String {
        switch self {
        case .integer: "INTEGER"
        case .double: "REAL"
        case .text: "TEXT"
        case .boolean: "INTEGER"
        case .timestamp: "TEXT"
        case .blob: "BLOB"
        }
    }
}

public protocol SQLRepresentable {
    static var sqlType: SQLType { get }
    static func sqlValue(_ value: Self) -> SQLValue
}

extension Int: SQLRepresentable {
    public static let sqlType: SQLType = .integer
    public static func sqlValue(_ value: Int) -> SQLValue { .integer(value) }
}

extension Double: SQLRepresentable {
    public static let sqlType: SQLType = .double
    public static func sqlValue(_ value: Double) -> SQLValue { .double(value) }
}

extension String: SQLRepresentable {
    public static let sqlType: SQLType = .text
    public static func sqlValue(_ value: String) -> SQLValue { .text(value) }
}

extension Bool: SQLRepresentable {
    public static let sqlType: SQLType = .boolean
    public static func sqlValue(_ value: Bool) -> SQLValue { .boolean(value) }
}

extension Date: SQLRepresentable {
    public static let sqlType: SQLType = .timestamp
    public static func sqlValue(_ value: Date) -> SQLValue { .timestamp(value) }
}

extension Data: SQLRepresentable {
    public static let sqlType: SQLType = .blob
    public static func sqlValue(_ value: Data) -> SQLValue { .blob(value) }
}
