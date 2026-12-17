// The control: every line here must compile. If it doesn't, the setup is broken, and the
// failure cases would fail for the wrong reason.

import Foundation
import SQLucid

typealias Timestamp = Date

@Schema
struct Period {
  @Column(default: Date(timeIntervalSince1970: 1_767_225_600)) let start: Date
  @Column(default: Date.distantFuture) let end: Timestamp
}

// A quote and a combining mark are one Character, and the quote still needs escaping.
@Schema(name: "odd\"\u{301}")
struct Odd {
  @Column(name: "say\"\u{301}") let say: String
}

// SQLite folds only ASCII letters, so these are two names. An #if without a @Column is fine.
@Schema
struct Accents {
  @Column(name: "é") let lower: String
  @Column(name: "É") let upper: String
  #if DEBUG
    var note: String { "" }
  #endif
}

// Every form of integer and floating-point literal Swift takes, and Int64's extremes.
@Schema
struct Literals {
  @Column(default: 1_000) let a: Int
  @Column(default: 0xFF) let b: Int64
  @Column(default: -9_223_372_036_854_775_808) let c: Int64
  @Column(default: +9_223_372_036_854_775_807) let d: Int64?
  @Column(default: 1_000.5) let e: Double
  @Column(default: -1e-3) let f: Double
  @Column(.primaryKey, .autoIncrement) let id: Int64
}

@Schema
struct Reply {
  @Column(.primaryKey, .autoIncrement) let id: Int
  @Column(references: Post.self, onDelete: .cascade) let post: Int
  @Column(references: Reply.self, onDelete: .setNull, onUpdate: .cascade) let parent: Int?
  @Column(references: User.self, column: "name") let author: String
}

func valid() throws {
  _ = try SQLRenderer().render(
    Query {
      SELECT {
        User.id
        COUNT(*)
      }
      FROM(User.self)
      WHERE { active }
    })
  _ = Query {
    SELECT(*)
    FROM(User.self)
    JOIN(Post.self) { User.id == Post.userId }
    LEFT_JOIN(Post.as("p")) {
      User.id == Post.as("p").userId
      OR {
        Post.as("p").title == "a"
        if let maybe = Optional("b") { Post.as("p").title == maybe }
      }
    }
    WHERE {
      User.flag == true
      OR {
        User.email == nil
        NOT { User.active }
      }
    }
    ORDER_BY {
      User.email.ascending()
      if Bool.random() { User.name.lower().descending() }
      Post.as("p").id.descending()
    }
    LIMIT(20, offset: 40)
  }
  _ = Query {
    SELECT(*)
    FROM(User.self)
    LIMIT(1)
  }
  _ = Query {
    SELECT_DISTINCT {
      User.name
      User.email.lower()
    }
    FROM(User.self)
    WHERE { User.active }
  }
  _ = Query {
    SELECT_DISTINCT(*)
    FROM(User.self)
  }
  _ = Query {
    SELECT {
      User.active
      COUNT(*)
    }
    FROM(User.self)
    GROUP_BY {
      User.active
      User.name.lower()
    }
    HAVING {
      COUNT(*) > 1
      if Bool.random() { User.id.max() < 100 }
    }
    ORDER_BY { COUNT(*).descending() }
  }
  _ = name == "x"
  _ = name.upper() == name.lower()
  _ = age.avg() > age
  _ = score >= id
  _ = name.like(name.lower())
  _ = age.between(id, age.max())
  _ = age.notBetween(1, 2)
  _ = age.isIn([id])
  _ = !active || active
  _ = name.coalesce(with: name.upper()).coalesce(with: "x")
  let sum: SQLExpression<Int> = 1 + age * id - 2
  let optionalSums: [SQLExpression<Int?>] = [parentId + 1, age + parentId, parentId - age]
  let quotients: [SQLExpression<Int?>] = [
    parentId / 2, 100 / age, age / id, parentId % age, 7 % age,
  ]
  let price: SQLExpression<Double> = score * age.asDouble() + 0.5
  let ratio: SQLExpression<Double?> = parentId.asDouble() / COUNT(*).asDouble()
  _ = (sum, optionalSums, quotients, price, ratio)
  _ = User.update { old in .id(old.id + 1) }
  _ = User.update { old in .id(old.id / 2 + old.id % 2) }
  _ = User.update { old in .id((100 / old.id).coalesce(with: 0)) }
  _ = User.delete(where: User.id < 1)
  _ = User.delete()
  let maybe: String? = nil
  // swift-format-ignore
  _ = User.update(where: User.active) {
    .id(User.name.length())
    .email(User.name)
    .flag(User.active)
    if let maybe {
      .name(maybe)
    }
  }
  _ = User.update(mode: .orIgnore) { .email(nil) }
  // swift-format-ignore
  _ = User.update(where: User.id == 1) { old in
    .name(old.name.upper())
    .email(old.email.coalesce(with: old.name))
    if let maybe {
      .name(maybe)
    }
  }
  _ = User.update { old in .id(old.id).flag(old.active) }
  _ = User.update(where: User.active, mode: .orAbort) { .name($0.name.lower()) }
  _ = Query {
    SELECT(*)
    FROM(User.self)
    WHERE { email == nil && email != "x" && email.isNot(name) && parentId > 1 }
  }
  _ = age == parentId && parentId == age && parentId.isIn([1]) && email.like("a%")
  // swift-format-ignore
  _ = User.insert(mode: .orIgnore) {
    .id(1)
    .name("Ada")
    .email(maybe)
    if let maybe {
      .flag(maybe.isEmpty)
    }
  }
  .onConflictUpdate(columns: .id) { old, excluded in
    .name(excluded.name)
    .email(old.email.coalesce(with: excluded.email))
  }
  _ = User.insert { .id(1) }.onConflictUpdate { _, excluded in .flag(excluded.flag) }
  _ = User.insert { .id(1) }.onConflictDoNothing()
  _ = User.insert { .id(1) }.onConflictDoNothing(columns: .id, .name)
  _ = User.insert { .id(1) }.onConflictUpdate { .name("x") }
  // swift-format-ignore
  _ = User.insert([(1, "Ada"), (2, "Bob")]) { user in
    .id(user.0)
    .name(user.1)
    .email(nil)
  }
  _ = User.insert { .id(1).name("Ada") }
  _ = try SQLRenderer().render(.insert(User.insertDefaultValues()))
  _ = SQLRenderer().render(User.insertDefaultValues(mode: .orIgnore))
  _ = User.index(name: "i", columns: .name)
  _ = User.index(name: "i", columns: .name, .email, isUnique: true)
  _ = table.index(name: "i", columns: name, email)
  _ = User.schema.addColumn(Column<String?>(name: "bio"))
  _ = User.schema.addColumn(Column<Int?>(name: "score").default(1))
  _ = User.schema.addColumn(Column<Int>(name: "score"), default: 0)
  let total: SQLExpression<Int> = age.sum().coalesce(with: 0)
  let lowered: SQLExpression<String> = email.lower().coalesce(with: name)
  _ = (total, lowered)
}
