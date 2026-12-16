// AUTOINCREMENT is only for integers.
// expected-error: requires the types 'String' and 'Int' be equivalent

import SQLucid

@Schema
struct Failure {
  @Column(.primaryKey, .autoIncrement) let id: String
}
