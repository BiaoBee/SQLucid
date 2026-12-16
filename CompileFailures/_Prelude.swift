// Shared declarations for the compile-failure cases. See README.md.

import Foundation
import SQLucid

let id = Column<Int>(name: "id")
let age = Column<Int>(name: "age")
let score = Column<Double>(name: "score")
let name = Column<String>(name: "name")
let active = Column<Bool>(name: "active")
let email = Column<String?>(name: "email")
let parentId = Column<Int?>(name: "parent_id")
let table = TableSchema(name: "t", columns: [id, age, score, name, active, email, parentId])

@Schema(name: "users")
struct User {
  @Column(.primaryKey) let id: Int
  @Column let name: String
  @Column let email: String?
  @Column let active: Bool
  @Column let flag: Bool?
}

@Schema(name: "posts")
struct Post {
  @Column(.primaryKey) let id: Int
  @Column(name: "user_id") let userId: Int
  @Column let title: String
}
