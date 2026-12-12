// A non-optional column can't be compared with nil in a query.
// expected-error: 'nil' is not compatible

import SQL

func failure() {
  _ = Query {
    SELECT(*)
    FROM(User.self)
    WHERE { User.name == nil }
  }
}
