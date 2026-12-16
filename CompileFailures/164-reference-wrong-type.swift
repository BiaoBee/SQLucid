// A foreign key has the type of the column it references.
// expected-error: requires the types 'String' and 'Int' be equivalent

import SQLucid

@Schema
struct Failure {
  @Column(.primaryKey) let id: Int
  @Column(references: User.self) let userId: String
}
