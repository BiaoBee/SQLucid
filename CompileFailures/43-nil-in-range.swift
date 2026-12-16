// A NULL BETWEEN bound never matches.
// expected-error: 'nil' is not compatible

import SQLucid

func failure() {
  _ = parentId.between(nil, 3)
}
