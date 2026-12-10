// A non-optional column can't be compared with nil in a query.
// expected-error: 'nil' is not compatible

import SQL

func failure() {
  _ = table.select().where(name == nil)
}
