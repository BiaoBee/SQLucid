// Rendering a write can fail on values, such as lines all skipped by if, so it needs try.
// expected-error: call can throw but is not marked with 'try'

import SQLucid

func failure() throws {
  _ = SQLRenderer().render(User.update { .name("x") })  // error
}
