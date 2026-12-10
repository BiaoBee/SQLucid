// Shared declarations for the compile-failure cases. See README.md.

import Foundation
import SQL

let id = Column<Int>(name: "id")
let age = Column<Int>(name: "age")
let score = Column<Double>(name: "score")
let name = Column<String>(name: "name")
let active = Column<Bool>(name: "active")
let email = Column<String?>(name: "email")
let parentId = Column<Int?>(name: "parent_id")
let table = TableSchema(name: "t", columns: [id, age, score, name, active, email, parentId])
