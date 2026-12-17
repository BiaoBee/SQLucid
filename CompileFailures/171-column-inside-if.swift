// @Schema can't tell which branch of #if is compiled, so it would leave the column out.
// expected-error: @Column can't be inside #if
// expected-error-count: 1

import SQLucid

@Schema
struct Failure {
  @Column let id: Int
  #if os(macOS)
    @Column let name: String
  #else
    @Column let title: String
  #endif
}
