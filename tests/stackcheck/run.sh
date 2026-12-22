#!/bin/sh
# The stack check must be able to fail, under whichever compiler $CC is: one that silently
# ignores the frame option, or replays a cached object without its warnings, passes everything.
root=$(cd "$(dirname "$0")/../.." && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/bbstacktest.XXXXXX") || exit 1
trap 'rm -rf "$tmp"' EXIT
printf 'void use(char *);\nvoid big_frame(void) { char b[32768]; use(b); }\n' >"$tmp/big.c"
printf 'void use(char *);\nvoid small_frame(void) { char b[64]; use(b); }\n' >"$tmp/small.c"
printf 'not C\n' >"$tmp/broken.c"
fail() { echo "FAIL stackcheck: $1"; printf '%s\n' "$out" | tail -5; exit 1; }
for run in first second; do
    out=$(LIMIT=16384 sh "$root/tools/stackcheck.sh" "$tmp/big.c" 2>&1) && fail "passed a 32 KB frame ($run run)"
    printf '%s\n' "$out" | grep -q '^stack frame too big: .*big\.c' || fail "did not name the big frame ($run run)"
done
out=$(LIMIT=16384 sh "$root/tools/stackcheck.sh" "$tmp/small.c" 2>&1) || fail "rejected a small frame"
out=$(sh "$root/tools/stackcheck.sh" "$tmp/broken.c" 2>&1) && fail "passed a file that does not compile"
echo "stackcheck tests: all passed"
