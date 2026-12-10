#!/bin/sh
# Checks that each case in CompileFailures/ fails to compile, with its expected error.
# A test target can't contain code that doesn't compile, so these run outside `swift test`.
#
# Usage: Scripts/check-compile-failures.sh

set -u
cd "$(dirname "$0")/.."

swift build --target SQL >/dev/null || exit 1
bin=$(swift build --show-bin-path)
dir=CompileFailures
typecheck() {
  swiftc -typecheck -parse-as-library -I "$bin" \
    -load-plugin-executable "$bin/SQLMacrosPlugin#SQLMacrosPlugin" \
    "$dir/_Prelude.swift" "$@" 2>&1
}

if ! output=$(typecheck "$dir/_Valid.swift"); then
  echo "FAIL $dir/_Valid.swift must compile:"
  echo "$output"
  exit 1
fi

failures=0
count=0
for case in "$dir"/[0-9]*.swift; do
  count=$((count + 1))
  expected=$(sed -n 's|^// expected-error: ||p' "$case")
  expected_count=$(sed -n 's|^// expected-error-count: ||p' "$case")
  if output=$(typecheck "$case"); then
    echo "FAIL $case compiled"
    failures=$((failures + 1))
  elif ! printf '%s\n' "$output" | grep "^$case:[0-9]*:[0-9]*: error: " | grep -qF -- "$expected"; then
    echo "FAIL $case did not report: $expected"
    printf '%s\n' "$output" | grep "error: " | sed 's/^/     /'
    failures=$((failures + 1))
  elif [ -n "$expected_count" ] \
    && [ "$(printf '%s\n' "$output" | grep -c "^$case:[0-9]*:[0-9]*: error: ")" -ne "$expected_count" ]; then
    echo "FAIL $case did not report exactly $expected_count error(s):"
    printf '%s\n' "$output" | grep "^$case:[0-9]*:[0-9]*: error: " | sed 's/^/     /'
    failures=$((failures + 1))
  fi
done

echo "$((count - failures)) of $count cases fail as expected"
[ "$failures" -eq 0 ]
