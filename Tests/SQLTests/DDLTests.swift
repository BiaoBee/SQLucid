import Testing
@testable import SQL

@Suite("DDL (SQLite)")
struct DDLTests {
    @Test func renders_create_table_with_constraints_and_primary_key() async throws {
        let id = Column<Int>(name: "id").notNull()
        let email = Column<String>(name: "email").notNull().unique()
        let active = Column<Bool>(name: "active").notNull().default(true)
        let age = Column<Int>(name: "age") // nullable by default

        #expect(active.defaultValue == true)

        let users = TableSchema(
            name: "users",
            columns: [id, email, active, age],
            primaryKey: ["id"],
            ifNotExists: true
        )

        let rendered = SQLRenderer().renderCreateTable(users)

        #expect(
            rendered
                == "CREATE TABLE IF NOT EXISTS \"users\" (\"id\" INTEGER NOT NULL, \"email\" TEXT NOT NULL UNIQUE, \"active\" INTEGER NOT NULL DEFAULT TRUE, \"age\" INTEGER, PRIMARY KEY (\"id\"))"
        )
    }

    @Test func renders_create_table_with_composite_primary_key() async throws {
        let userId = Column<Int>(name: "user_id").notNull()
        let role = Column<String>(name: "role").notNull()

        let memberships = TableSchema(
            name: "memberships",
            columns: [userId, role],
            primaryKey: ["user_id", "role"]
        )

        let rendered = SQLRenderer().renderCreateTable(memberships)

        #expect(
            rendered
                == "CREATE TABLE \"memberships\" (\"user_id\" INTEGER NOT NULL, \"role\" TEXT NOT NULL, PRIMARY KEY (\"user_id\", \"role\"))"
        )
    }

    @Test func renders_drop_table_statements() async throws {
        #expect(SQLRenderer().render(.dropTable(name: "users", ifExists: false)) == "DROP TABLE \"users\"")
        #expect(SQLRenderer().render(.dropTable(name: "users", ifExists: true)) == "DROP TABLE IF EXISTS \"users\"")
    }

    @Test func renders_create_and_drop_index_statements() async throws {
        let users = TableSchema(
            name: "users",
            columns: [
                Column<Int>(name: "id"),
                Column<String>(name: "email"),
                Column<String>(name: "name")
            ],
            primaryKey: ["id"]
        )

        let uniqueIndex = users.index(
            name: "idx_users_email",
            columns: ["email"],
            isUnique: true,
            ifNotExists: true
        )
        let regularIndex = users.index(
            name: "idx_users_name",
            columns: ["name"]
        )

        #expect(
            SQLRenderer().render(.createIndex(uniqueIndex))
                == "CREATE UNIQUE INDEX IF NOT EXISTS \"idx_users_email\" ON \"users\" (\"email\")"
        )
        #expect(
            SQLRenderer().render(.createIndex(regularIndex))
                == "CREATE INDEX \"idx_users_name\" ON \"users\" (\"name\")"
        )
        #expect(
            SQLRenderer().render(.dropIndex(name: "idx_users_email", ifExists: true))
                == "DROP INDEX IF EXISTS \"idx_users_email\""
        )
    }

    @Test func renders_alter_table_statements() async throws {
        let users = TableSchema(
            name: "users",
            columns: [
                Column<Int>(name: "id"),
                Column<String>(name: "name")
            ],
            primaryKey: ["id"]
        )

        let addEmail = users.addColumn(Column<String>(name: "email").notNull().unique())
        let addAge = users.addColumn(Column<Int>(name: "age").default(18))

        #expect(
            SQLRenderer().render(users.rename(to: "accounts"))
                == "ALTER TABLE \"users\" RENAME TO \"accounts\""
        )
        #expect(
            SQLRenderer().render(users.renameColumn("name", to: "full_name"))
                == "ALTER TABLE \"users\" RENAME COLUMN \"name\" TO \"full_name\""
        )
        #expect(
            SQLRenderer().render(addEmail)
                == "ALTER TABLE \"users\" ADD COLUMN \"email\" TEXT NOT NULL UNIQUE"
        )
        #expect(
            SQLRenderer().render(addAge)
                == "ALTER TABLE \"users\" ADD COLUMN \"age\" INTEGER DEFAULT 18"
        )
    }
}
