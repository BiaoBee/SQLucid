// AUTOINCREMENT is only for a primary key.
// expected-error: .autoIncrement needs the table's only primary key

import SQLucid

@Schema
struct Failure {
  @Column(.autoIncrement) let id: Int
}
