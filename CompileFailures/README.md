# Compile failures

Each numbered file here is code that must not compile. The first comment says why, and the `expected-error` line is a fragment of the error the compiler must report in that file. `_Prelude.swift` declares the columns the cases share, and `_Valid.swift` must compile, so a broken setup can't make every case look as if it passes.

Run them with:

```sh
Scripts/check-compile-failures.sh
```

The cases compile against the built `SQL` module from outside it, so they see only the public API. They are outside `Sources` and `Tests`, so SwiftPM doesn't build them.

Milestone 2 added cases 01 to 46: the AST can't be reached, and wrong types are rejected. Milestone 5 added 47 to 83, for the query DSL: clause order, empty blocks, lines that aren't conditions, and the query chain staying internal. Milestone 6 added 84 to 101, for typed writes in the leading-dot syntax, `User.insert { .id(1) }`: swapped, wrongly typed and nil values, a column of another table, lines that aren't a `.column(…)`, old-style `set` lines, empty blocks, string conflict targets, and the `TableSchema` write methods being internal. A wrong value reports which column it is and its type, on any line. Milestone 7 added 102 and 103, for the inventory.

Cases 125 to 131 are for `ORDER_BY`: clause order, an empty block, a line without a direction, and a direction used as a condition. Cases 132 to 137 are for `LIMIT`: clause order, and an offset without a limit. Cases 138 to 149 are for `GROUP_BY` and `HAVING`: clause order, `HAVING` without `GROUP_BY`, an empty block, `if` and `for` in `GROUP_BY`, and a `HAVING` line that isn't a condition. Cases 150 to 154 are for `SELECT_DISTINCT`: clause order, an empty block, and `if` inside it.

A case can also have an `expected-error-count` line, for the number of errors the file must report. The clause-order cases use it, so that one misplaced clause keeps reporting one error.

A line that ends in `// error` must report an error on that line. Milestone 7's cases 102 and 103 use it to check, one name per line, that everything the design's inventory makes internal or removes can't be reached.

To add a case, copy a numbered file, change the code and the reason, and set `expected-error` from the error you see. Keep the fragment short, such as the name of the operator or method, since the wording of errors changes between Swift versions.
