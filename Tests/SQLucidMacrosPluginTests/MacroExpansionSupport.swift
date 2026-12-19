#if os(macOS) || os(Linux) || os(Windows)
  import SQLucidMacrosPlugin
  import SwiftSyntaxMacroExpansion
  import SwiftSyntaxMacros
  import SwiftSyntaxMacrosGenericTestSupport
  import Testing

  private let macroSpecs: [String: MacroSpec] = [
    "Schema": MacroSpec(type: SchemaMacro.self, conformances: ["SQLTable", "SQLWritableTable"]),
    "Column": MacroSpec(type: ColumnMacro.self),
  ]

  func expectExpansion(
    _ source: String,
    expanded: String,
    diagnostics: [DiagnosticSpec] = [],
    sourceLocation: SourceLocation = #_sourceLocation
  ) {
    assertMacroExpansion(
      source,
      expandedSource: expanded,
      diagnostics: diagnostics,
      macroSpecs: macroSpecs,
      failureHandler: { failure in
        Issue.record("\(failure.message)", sourceLocation: sourceLocation)
      }
    )
  }

  /// One invalid input, the source left after expansion, and the single error it must produce.
  struct InvalidMacroCase: CustomTestStringConvertible, Sendable {
    let name: String
    let source: String
    let expanded: String
    let message: String
    let line: Int
    let column: Int

    var testDescription: String { name }
  }
#endif
