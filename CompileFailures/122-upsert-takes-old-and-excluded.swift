// An upsert block takes both rows or neither, so a lone parameter can't be mistaken for old.
// expected-error: expects 2 arguments, but 1 was used in closure body

import SQLucid

func failure() {
  _ = User.insert { .id(1) }.onConflictUpdate(columns: .id) { old in .name(old.name) }
}
