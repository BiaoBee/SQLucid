//
//  ForeignKeyTests.swift
//  SQLucid
//

import SQLucid
import Testing

@Suite("Foreign keys")
struct ForeignKeyTests {
  // Team and Player reference each other, and Player references itself.
  @Schema(name: "teams")
  struct Team {
    @Column(.primaryKey) let id: Int
    @Column(.unique) let code: String
    @Column(name: "captain_id", references: Player.self, onDelete: .setNull) let captainId: Int?
  }

  @Schema(name: "players")
  struct Player {
    @Column(.primaryKey) let id: Int
    @Column(name: "team_code", references: Team.self, column: "code", onUpdate: .cascade)
    let teamCode: String
    @Column(name: "mentor_id", references: Player.self) let mentorId: Int?
    @Column(default: 1, references: Team.self, onDelete: .setDefault, onUpdate: .noAction)
    let home: Int
  }

  private let renderer = SQLRenderer()

  @Test("CREATE TABLE renders each reference with its actions, after the other constraints")
  func testCreateTable() throws {
    #expect(
      try renderer.renderCreateTable(Team.schema)
        == #"CREATE TABLE "teams" ("id" INTEGER NOT NULL, "code" TEXT NOT NULL UNIQUE, "captain_id" INTEGER REFERENCES "players" ("id") ON DELETE SET NULL, PRIMARY KEY ("id"))"#
    )
    #expect(
      try renderer.renderCreateTable(Player.schema)
        == #"CREATE TABLE "players" ("id" INTEGER NOT NULL, "team_code" TEXT NOT NULL REFERENCES "teams" ("code") ON UPDATE CASCADE, "mentor_id" INTEGER REFERENCES "players" ("id"), "home" INTEGER NOT NULL DEFAULT 1 REFERENCES "teams" ("id") ON DELETE SET DEFAULT ON UPDATE NO ACTION, PRIMARY KEY ("id"))"#
    )
  }

  @Test("A hand-written column references another, and keeps it through unique and default")
  func testHandWritten() throws {
    let id = Column<Int>(name: "id", table: "users")
    let owner = Column<Int?>(name: "owner").references(id, onDelete: .restrict)
      .unique().default(3)
    #expect(
      try renderer.renderCreateTable(TableSchema(name: "pets", columns: [owner]))
        == #"CREATE TABLE "pets" ("owner" INTEGER UNIQUE DEFAULT 3 REFERENCES "users" ("id") ON DELETE RESTRICT)"#
    )
  }

  @Test("ADD COLUMN takes a foreign key without a default, and throws on one with a default")
  func testAddColumn() throws {
    let optional = Column<Int?>(name: "coach_id").references(Player.id)
    #expect(
      try renderer.render(Team.schema.addColumn(optional))
        == #"ALTER TABLE "teams" ADD COLUMN "coach_id" INTEGER REFERENCES "players" ("id")"#)

    let error = SQLRenderError.foreignKeyWithDefaultAdded(column: "coach_id")
    #expect(throws: error) { try renderer.render(Team.schema.addColumn(optional.default(1))) }
    #expect(throws: error) {
      try renderer.render(
        Team.schema.addColumn(Column<Int>(name: "coach_id").references(Player.id), default: 1))
    }
  }

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("A hand-written reference to a column without a table stops")
    func testReferenceWithoutTable() async {
      let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        let column = Column<Int>(name: "a").references(Column<Int>(name: "id"))
        _ = try? SQLRenderer().renderCreateTable(TableSchema(name: "t", columns: [column]))
      }
      expectStopMessage(result, "'a' references 'id', a column without a table")
    }
  #endif

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("A hand-written SET NULL on a NOT NULL column stops")
    func testSetNullOnNotNull() async {
      let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        let id = Column<Int>(name: "id", table: "users")
        let column = Column<Int>(name: "a").references(id, onDelete: .setNull)
        _ = try? SQLRenderer().renderCreateTable(TableSchema(name: "t", columns: [column]))
      }
      expectStopMessage(result, "ON DELETE SET NULL needs an optional column: 'a'")
    }
  #endif

  #if os(macOS) || os(Linux) || os(Windows)
    @Test("A hand-written SET DEFAULT on a NOT NULL column without a default stops")
    func testSetDefaultWithoutDefault() async {
      let result = await #expect(processExitsWith: .failure, observing: [\.standardErrorContent]) {
        let id = Column<Int>(name: "id", table: "users")
        let column = Column<Int>(name: "a").references(id, onUpdate: .setDefault)
        _ = try? SQLRenderer().renderCreateTable(TableSchema(name: "t", columns: [column]))
      }
      expectStopMessage(result, "ON UPDATE SET DEFAULT needs a default or an optional column: 'a'")
    }
  #endif
}
