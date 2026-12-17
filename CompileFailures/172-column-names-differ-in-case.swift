// SQLite ignores the case of names, so it would reject this table.
// expected-error: has the same name as 'id'
// expected-error-count: 1

import SQLucid

@Schema
struct Failure {
  @Column let id: Int
  // swift-format-ignore: AlwaysUseLowerCamelCase
  @Column let ID: Int
}
