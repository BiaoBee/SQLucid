// Date.now changes on each launch, also for a column whose type is an alias of Date.
// expected-error: default for Date must be a fixed date
// expected-error-count: 1

import Foundation
import SQLucid

typealias Timestamp = Date

@Schema
struct Failure {
  @Column(default: Date.now) let at: Timestamp
}
