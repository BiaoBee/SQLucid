import Testing
@testable import SQL

@Suite("DML (SQLite)")
struct DMLTests {
    @Test func renders_single_row_insert() async throws {
        let users = TableSchema(
            name: "users",
            columns: [
                Column<Int>(name: "id"),
                Column<String>(name: "name"),
                Column<Int>(name: "age")
            ],
            primaryKey: ["id"]
        )

        let statement = users.insert(
            columns: ["id", "name", "age"],
            rows: [[.integer(1), .text("Biao"), .integer(18)]]
        )

        #expect(
            SQLRenderer().render(statement)
                == "INSERT INTO \"users\" (\"id\", \"name\", \"age\") VALUES (1, 'Biao', 18)"
        )
    }

    @Test func renders_inferred_column_insert_and_default_values() async throws {
        let users = TableSchema(
            name: "users",
            columns: [
                Column<Int>(name: "id"),
                Column<String>(name: "name"),
                Column<Int>(name: "age")
            ],
            primaryKey: ["id"]
        )

        let inferred = users.insert([
            .integer(1),
            .text("Biao"),
            .integer(18)
        ])
        let defaults = users.insertDefaultValues()

        #expect(
            SQLRenderer().render(inferred)
                == "INSERT INTO \"users\" (\"id\", \"name\", \"age\") VALUES (1, 'Biao', 18)"
        )
        #expect(
            SQLRenderer().render(defaults)
                == "INSERT INTO \"users\" DEFAULT VALUES"
        )
    }

    @Test func renders_multi_row_insert_with_conflict_mode() async throws {
        let users = TableSchema(
            name: "users",
            columns: [
                Column<Int>(name: "id"),
                Column<String>(name: "name"),
                Column<Int>(name: "age")
            ],
            primaryKey: ["id"]
        )

        let statement = users.insert(
            columns: ["id", "name", "age"],
            rows: [
                [.integer(1), .text("Biao"), .integer(18)],
                [.integer(2), .text("Luo"), .integer(21)]
            ],
            mode: .orIgnore
        )

        #expect(
            SQLRenderer().render(statement)
                == "INSERT OR IGNORE INTO \"users\" (\"id\", \"name\", \"age\") VALUES (1, 'Biao', 18), (2, 'Luo', 21)"
        )
    }

    @Test func renders_update_with_where_clause_and_expression_assignment() async throws {
        let users = TableSchema(
            name: "users",
            columns: [
                Column<Int>(name: "id"),
                Column<String>(name: "name"),
                Column<Int>(name: "age"),
                Column<Bool>(name: "active")
            ],
            primaryKey: ["id"]
        )

        let name = Column<String>(name: "name")
        let age = Column<Int>(name: "age")
        let active = Column<Bool>(name: "active")

        let statement = users.update(
            assignments: [
                name.set(name.lower()),
                age.set(21),
                active.set(true)
            ],
            where: age > 18
        )

        #expect(
            SQLRenderer().render(statement)
                == "UPDATE \"users\" SET \"name\" = LOWER(\"name\"), \"age\" = 21, \"active\" = TRUE WHERE (\"age\" > 18)"
        )
    }

    @Test func renders_update_with_conflict_resolution() async throws {
        let users = TableSchema(
            name: "users",
            columns: [
                Column<Int>(name: "id"),
                Column<String>(name: "name")
            ],
            primaryKey: ["id"]
        )

        let statement = users.update(
            assignments: [
                Column<String>(name: "name").set("Biao")
            ],
            mode: .orIgnore
        )

        #expect(
            SQLRenderer().render(statement)
                == "UPDATE OR IGNORE \"users\" SET \"name\" = 'Biao'"
        )
    }

    @Test func renders_delete_statements() async throws {
        let users = TableSchema(
            name: "users",
            columns: [
                Column<Int>(name: "id"),
                Column<String>(name: "name"),
                Column<Int>(name: "age")
            ],
            primaryKey: ["id"]
        )

        let statement = users.delete(where: Column<Int>(name: "age") < 18)

        #expect(
            SQLRenderer().render(statement)
                == "DELETE FROM \"users\" WHERE (\"age\" < 18)"
        )
    }

    @Test func renders_upsert_with_do_nothing_and_do_update() async throws {
        let users = TableSchema(
            name: "users",
            columns: [
                Column<Int>(name: "id"),
                Column<String>(name: "name"),
                Column<Int>(name: "age")
            ],
            primaryKey: ["id"]
        )

        let doNothing = users
            .insert(columns: ["id", "name", "age"], rows: [[.integer(1), .text("Biao"), .integer(18)]])
            .onConflictDoNothing(columns: ["id"])

        let doUpdate = users
            .insert(columns: ["id", "name", "age"], rows: [[.integer(1), .text("Biao"), .integer(18)]])
            .onConflictUpdate(
                columns: ["id"],
                assignments: [
                    Column<String>(name: "name").set(Column<String>(name: "name").excluded),
                    Column<Int>(name: "age").set(Column<Int>(name: "age").excluded)
                ]
            )

        #expect(
            SQLRenderer().render(doNothing)
                == "INSERT INTO \"users\" (\"id\", \"name\", \"age\") VALUES (1, 'Biao', 18) ON CONFLICT (\"id\") DO NOTHING"
        )
        #expect(
            SQLRenderer().render(doUpdate)
                == "INSERT INTO \"users\" (\"id\", \"name\", \"age\") VALUES (1, 'Biao', 18) ON CONFLICT (\"id\") DO UPDATE SET \"name\" = excluded.\"name\", \"age\" = excluded.\"age\""
        )
    }
}
