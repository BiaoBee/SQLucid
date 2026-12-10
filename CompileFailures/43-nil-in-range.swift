// A NULL BETWEEN bound never matches.
// expected-error: 'nil' is not compatible

import SQL

func failure() {
  _ = parentId.between(nil, 3)
}
