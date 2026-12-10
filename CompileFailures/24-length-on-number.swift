// LENGTH needs text or a blob.
// expected-error: 'length'

import SQL

func failure() {
  _ = age.length()
}
