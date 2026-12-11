# Compile failures

Each numbered file here is code that must not compile. The first comment says why, and the `expected-error` line is a fragment of the error the compiler must report in that file. `_Prelude.swift` declares the columns the cases share, and `_Valid.swift` must compile, so a broken setup can't make every case look as if it passes.

Run them with:

```sh
Scripts/check-compile-failures.sh
```

The cases compile against the built `SQL` module from outside it, so they see only the public API. They are outside `Sources` and `Tests`, so SwiftPM doesn't build them.

Milestone 2 added cases 01 to 46: the AST can't be reached, and wrong types are rejected. Milestone 5 added 47 to 83, for the query DSL: clause order, empty blocks, lines that aren't conditions, and the query chain staying internal. Milestone 6 added 84 to 100, for typed inserts and update blocks: swapped, wrongly typed and nil values, lines that aren't a `set`, empty blocks, string conflict targets, and the untyped inserts and `assignments:` arrays being gone. The prelude uses `@Schema`, so the script loads the macro plugin.

A case can also have an `expected-error-count` line, for the number of errors the file must report. The clause-order cases use it, so that one misplaced clause keeps reporting one error.

To add a case, copy a numbered file, change the code and the reason, and set `expected-error` from the error you see. Keep the fragment short, such as the name of the operator or method, since the wording of errors changes between Swift versions.
