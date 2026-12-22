#!/bin/sh
# stackcheck.sh - fail if a function needs a big stack frame. AmigaOS 4 runs commands on as
# little as 64 KB of stack (the $STACK cookie is not always honoured), so nothing outside the
# host-only posix layer may use more than LIMIT bytes (a 112 KB frame in main once corrupted
# memory on every run on the guest). With file arguments, checks those files instead.
root=$(cd "$(dirname "$0")/.." && pwd)
LIMIT=${LIMIT:-16384}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/bbstack.XXXXXX") || exit 1
[ $# -gt 0 ] || set -- "$root"/src/runtime/*.c "$root"/src/runtime/a3d/*.c "$root"/src/runtime/audio/*.c \
    "$root"/src/compiler/*.c "$root"/src/vm/*.c "$root"/src/main/*.c
bad=0
# A macro name new on every run: zig cc caches objects, and a cache hit prints no warnings.
fresh=BB_STACKCHECK_${tmp##*.}
# The compiler's own frame warning, not -fstack-usage: clang (zig cc) accepts that flag but
# writes no .su file. Not -Werror=frame-larger-than=N, which clang ignores.
for f in "$@"; do
    if ! LC_ALL=C ${CC:-cc} -std=gnu99 -O2 -Wframe-larger-than="$LIMIT" -D"$fresh" -I"$root/src" -I"$root/src/runtime" -c "$f" -o "$tmp/out.o" 2>"$tmp/err"; then
        echo "stack check: cannot compile $f"
        cat "$tmp/err"
        bad=1
    elif grep -e '-Wframe-larger-than' "$tmp/err" >"$tmp/big"; then
        sed 's/^/stack frame too big: /' "$tmp/big"
        bad=1
    fi
done
rm -rf "$tmp"
[ $bad -eq 0 ] && echo "stack check: no frame over $LIMIT bytes"
exit $bad
