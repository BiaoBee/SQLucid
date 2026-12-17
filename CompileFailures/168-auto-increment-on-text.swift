// AUTOINCREMENT is only for integers.
// expected-error: requires that 'String' conform to 'SQLInteger'

import SQLucid

@Schema
struct Failure {
  @Column(.primaryKey, .autoIncrement) let id: String
}
