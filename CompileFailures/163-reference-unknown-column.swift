// A foreign key names a property of the referenced table.
// expected-error: type 'User' has no member 'idd'

import SQLucid

@Schema
struct Failure {
  @Column(.primaryKey) let id: Int
  @Column(references: User.self, column: "idd") let userId: Int
}
