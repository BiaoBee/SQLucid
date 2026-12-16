// ON DELETE SET NULL needs a column that can be NULL.
// expected-error: onDelete: .setNull needs an optional property

import SQLucid

@Schema
struct Failure {
  @Column(.primaryKey) let id: Int
  @Column(references: User.self, onDelete: .setNull) let userId: Int
}
