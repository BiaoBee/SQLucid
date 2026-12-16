// excluded has the inserted table's columns: another name reports so, on that name.
// expected-error: 'subscript(dynamicMember:)' is unavailable: not a column of this table

import SQLucid

func failure() {
  _ = User.insert { .id(1) }.onConflictUpdate(columns: .id) { _, excluded in
    .name(excluded.title)  // error
  }
  _ = User.insert { .id(1) }.onConflictUpdate { _, excluded in
    .name(excluded.nmae.upper())  // error
  }
}
