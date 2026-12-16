// old is the row being updated: a name that isn't one of its columns reports so, on that name.
// expected-error: 'subscript(dynamicMember:)' is unavailable: not a column of this table

import SQLucid

func failure() {
  _ = User.update(where: User.id == 1) { old in .name(old.nmae.upper()) }  // error
  _ = User.update { old in .name(old.title) }  // error
}
