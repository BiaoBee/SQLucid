//
//  MacroTests.swift
//  SQLTests
//
//  Created by Biao Luo on 23/04/2026.
//

import Testing
@testable import SQL

@Suite("Macros")
struct MacroTests {
    @Schema(name: "users", ifNotExists: true)
    struct User {
        @Column(primaryKey: true) let id: Int
        @Column(unique: true) let email: String
        @Column(default: "Anonymous") let name: String
        @Column(nullable: true) let age: Int
        @Column(default: true) let active: Bool
        @Column let notes: String?
        let ignored: String
    }

    @Schema
    struct Book {
        @Column let id: Int
        @Column let name: String
        @Column(name: "isbn_code") let isbn: String
        let ignored: Bool
    }

    @Test func generates_schema_and_columns_from_model_properties() async throws {
        #expect(User.schema.name == "users")
        #expect(User.schema.primaryKey == ["id"])
        #expect(User.schema.ifNotExists)
        #expect(User.schema.columns.count == 6)

        #expect(User.id.name == "id")
        #expect(User.id.sqlType == .integer)
        #expect(User.email.sqlType == .text)
        #expect(User.name.sqlType == .text)
        #expect(User.age.sqlType == .integer)
        #expect(User.notes.sqlType == .text)

        let rendered = SQLRenderer().renderCreateTable(User.schema)
        #expect(
            rendered
                == "CREATE TABLE IF NOT EXISTS \"users\" (\"id\" INTEGER NOT NULL, \"email\" TEXT NOT NULL UNIQUE, \"name\" TEXT NOT NULL DEFAULT 'Anonymous', \"age\" INTEGER, \"active\" INTEGER NOT NULL DEFAULT TRUE, \"notes\" TEXT, PRIMARY KEY (\"id\"))"
        )

        let bookRendered = SQLRenderer().renderCreateTable(Book.schema)
        #expect(
            bookRendered
                == "CREATE TABLE \"book\" (\"id\" INTEGER NOT NULL, \"name\" TEXT NOT NULL, \"isbn_code\" TEXT NOT NULL)"
        )
    }

    @Test func generated_columns_work_in_queries() async throws {
        let query = User.schema
            .select([User.id, User.email, User.name])
            .where((User.email.like("%@example.com")) && (User.age.isNull))

        let rendered = SQLRenderer().render(query)

        #expect(
            rendered
                == "SELECT \"id\", \"email\", \"name\" FROM \"users\" WHERE ((\"email\" LIKE '%@example.com') AND (\"age\" IS NULL))"
        )
    }
}
