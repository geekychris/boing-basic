#!/bin/sh
# sqlite-deps.sh - part of `make test`: the sqlite extension tests need sqlite3.h and libsqlite3.
# Use the compiler's own if it has them, else build a pinned, checksummed SQLite amalgamation
# into build/deps (the Makefile's test target adds it to CPATH and LIBRARY_PATH). A download or
# build failure fails the run: it is not a reason to skip tests.
set -e
root=$(cd "$(dirname "$0")/.." && pwd)
deps=$root/build/deps
ver=3400100
sum=49112cc7328392aa4e3e5dae0b2f6736d0153430143d21f69327788ff4efe734
mkdir -p "$deps"
# a library built here by another compiler is not reused
cc_id="${CC:-cc} $(${CC:-cc} --version 2>/dev/null || true)"
if [ "$(cat "$deps/sqlite.cc" 2>/dev/null)" != "$cc_id" ]; then
    rm -f "$deps/lib/libsqlite3.a" "$deps/include/sqlite3.h"
fi
tmp=$(mktemp -d "$deps/sqlite.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
printf '#include <sqlite3.h>\nint main(void) { return !sqlite3_libversion(); }\n' > "$tmp/probe.c"
if ${CC:-cc} "$tmp/probe.c" -o "$tmp/probe" -lsqlite3 >/dev/null 2>&1; then
    if [ -f "$deps/lib/libsqlite3.a" ]; then echo "sqlite: using build/deps"; else echo "sqlite: using system"; fi
    exit 0
fi
if [ -f "$deps/include/sqlite3.h" ] && [ -f "$deps/lib/libsqlite3.a" ]; then
    echo "sqlite: using build/deps"
    exit 0
fi
zip=$tmp/sqlite.zip
curl -fsSL --retry 3 -o "$zip" "https://sqlite.org/2022/sqlite-amalgamation-$ver.zip"
if command -v sha256sum >/dev/null 2>&1; then got=$(sha256sum "$zip"); else got=$(shasum -a 256 "$zip"); fi
if [ "${got%% *}" != "$sum" ]; then
    echo "sqlite: checksum mismatch for sqlite-amalgamation-$ver.zip" >&2
    exit 1
fi
python3 -I -m zipfile -e "$zip" "$tmp"
src=$tmp/sqlite-amalgamation-$ver
${CC:-cc} -O2 -DSQLITE_OMIT_LOAD_EXTENSION -c "$src/sqlite3.c" -o "$tmp/sqlite3.o"
mkdir -p "$deps/include" "$deps/lib"
cp "$src/sqlite3.h" "$deps/include/"
ar rcs "$tmp/libsqlite3.a" "$tmp/sqlite3.o"
mv "$tmp/libsqlite3.a" "$deps/lib/"
printf '%s\n' "$cc_id" >"$deps/sqlite.cc"
echo "sqlite: built $ver into build/deps"
