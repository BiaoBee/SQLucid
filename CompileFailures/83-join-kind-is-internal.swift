// JoinKind is internal.
// expected-error: cannot find 'JoinKind' in scope

import SQLucid

func failure() {
  _ = JoinKind.self
}
