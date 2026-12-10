// JoinKind is internal.
// expected-error: cannot find 'JoinKind' in scope

import SQL

func failure() {
  _ = JoinKind.self
}
