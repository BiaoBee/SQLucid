# Compile failures

Each numbered file here is code that must not compile. The first comment says why, and the `expected-error` line is a fragment of the error the compiler must report in that file. `_Prelude.swift` declares the columns the cases share, and `_Valid.swift` must compile, so a broken setup can't make every case look as if it passes.

Run them with:

```sh
Scripts/check-compile-failures.sh
```

The cases compile against the built `SQL` module from outside it, so they see only the public API. They are outside `Sources` and `Tests`, so SwiftPM doesn't build them.

Milestone 2 added these cases: the AST can't be reached, and wrong types are rejected. Milestone 5 adds the query DSL's cases, such as clause order.

To add a case, copy a numbered file, change the code and the reason, and set `expected-error` from the error you see. Keep the fragment short, such as the name of the operator or method, since the wording of errors changes between Swift versions.
