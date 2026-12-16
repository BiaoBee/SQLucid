// A foreign key references a @Schema type.
// expected-error: cannot convert value of type 'Int.Type' to expected argument type 'any SQLTable.Type'

import SQLucid

@Schema
struct Failure {
  @Column(.primaryKey) let id: Int
  @Column(references: Int.self) let userId: Int
}
