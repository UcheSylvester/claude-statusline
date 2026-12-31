#!/bin/bash
# Shared setup for the test files, which load it first. Not run on its own.

# Ignore the settings of the person running the tests.
unset ${!STATUSLINE_@} CLAUDE_CONFIG_DIR
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 TZ=UTC

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

passed=0 failed=0
check() { # name, expected, actual
  if [ "$2" = "$3" ]; then
    passed=$((passed + 1)); echo "ok   $1"
  else
    failed=$((failed + 1)); printf 'FAIL %s\n  expected: %q\n  actual:   %q\n' "$1" "$2" "$3"
  fi
}

finish() { # last line of every test file: prints totals, fails if any test failed
  echo "$passed passed, $failed failed"
  [ "$failed" -eq 0 ]
}
