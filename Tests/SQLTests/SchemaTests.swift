import Testing
@testable import SQL

@Suite("Schema")
struct SchemaTests {
    @Test func column_preserves_name_and_derived_sql_type() async throws {
        let id = Column<Int>(name: "id")
        let name = Column<String>(name: "name")
        let active = Column<Bool>(name: "active")

        #expect(id.name == "id")
        #expect(id.sqlType == .integer)

        #expect(name.name == "name")
        #expect(name.sqlType == .text)

        #expect(active.name == "active")
        #expect(active.sqlType == .boolean)
    }

    @Test func table_schema_keeps_schema_metadata_and_heterogeneous_columns() async throws {
        let schema = TableSchema(
            name: "users",
            columns: [
                Column<Int>(name: "id"),
                Column<String>(name: "name"),
                Column<Int>(name: "age")
            ],
            primaryKey: ["id"]
        )

        #expect(schema.name == "users")
        #expect(schema.primaryKey == ["id"])
        #expect(schema.columns.count == 3)

        #expect(schema.columns[0].name == "id")
        #expect(schema.columns[0].sqlType == .integer)

        #expect(schema.columns[1].name == "name")
        #expect(schema.columns[1].sqlType == .text)

        #expect(schema.columns[2].name == "age")
        #expect(schema.columns[2].sqlType == .integer)
    }

    @Test func column_representable_supports_runtime_inspection_without_losing_type_information() async throws {
        let columns: [any ColumnRepresentable] = [
            Column<Int>(name: "id"),
            Column<String>(name: "email")
        ]

        let inspected = columns.map { "\($0.name):\($0.sqlType)" }

        #expect(inspected.count == 2)
        #expect(inspected[0].contains("id"))
        #expect(inspected[1].contains("email"))
    }
}
