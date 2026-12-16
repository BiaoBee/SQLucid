// Date() is when the schema was made, not when a row is inserted.
// expected-error: default for Date must be a fixed date
// expected-error-count: 1

import Foundation
import SQL

@Schema
struct Failure {
  @Column(default: Date()) let at: Date
}
