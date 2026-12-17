import Foundation
import SQLucid
import Testing

// This target uses MainActor default isolation, the default for new Xcode apps, so every
// declaration here without an annotation is on the main actor. The models below have none.

enum Role: String, SQLRepresentable, Sendable {
  case admin, member
  static let sqlType: SQLType = .text
  static func sqlValue(_ value: Role) -> SQLValue { .text(value.rawValue) }
}

@Schema(name: "authors")
struct Author {
  @Column(.primaryKey, .autoIncrement) let id: Int
  @Column(name: "display_name", default: "Anonymous") let name: String
  @Column(.unique) let email: String
  @Column(default: Date.distantPast) let joined: Date
  @Column let role: Role
  @Column let bio: String?
}

@Schema(name: "posts", primaryKey: ["author_id", "slug"], ifNotExists: true)
struct Post {
  @Column(name: "author_id", references: Author.self, onDelete: .cascade) let authorId: Int
  @Column let slug: String
  @Column let score: Score?
  @Column(references: Author.self, column: "email", onDelete: .setNull) let editor: String?
}

@Suite("MainActor default isolation")
struct MainActorIsolationTests {
  @Test("Models render on the main actor")
  @MainActor
  func testOnMainActor() throws {
    let sql = try SQLRenderer().renderCreateTable(Author.schema)
    #expect(sql.hasPrefix(#"CREATE TABLE "authors""#))
  }

  @Test("Models render and write off the main actor")
  nonisolated func testOffMainActor() async throws {
    let rendered = try await Task.detached {
      let renderer = SQLRenderer()
      let author = Author.as("a")
      return try [
        renderer.renderCreateTable(Author.schema),
        renderer.renderCreateTable(Post.schema),
        renderer.render(
          Query {
            SELECT { author.name }
            FROM(author)
            WHERE { author.role == Role.admin }
          }
        ).sql,
        renderer.render(
          .insert(Author.insert { .name("Ada").email("ada@example.com").role(.admin) })
        ).sql,
        renderer.render(.update(Author.update(where: Author.id == 1) { .bio(nil) })).sql,
      ]
    }.value
    #expect(rendered.count == 5)
    #expect(rendered[1].contains("ON DELETE SET NULL"))
    #expect(rendered[1].contains(#""score" INTEGER"#))
  }
}

// A conformance in an extension isn't inferred nonisolated, so it says so. Without
// `nonisolated` it doesn't compile.
struct Score: Sendable {
  let value: Int
}

nonisolated extension Score: SQLRepresentable {
  static let sqlType: SQLType = .integer
  static func sqlValue(_ value: Score) -> SQLValue { .integer(value.value) }
}
