#!/bin/sh
# The host Mesa library must be rebuilt when the compiler changes: one left by another compiler
# can link and then crash. Runs a copy of third_party/mesa/build.sh with a stub make and two
# stub compilers. Needs the Mesa tarball that `make opengl` downloads.
root=$(cd "$(dirname "$0")/../.." && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/bbmesatest.XXXXXX") || exit 1
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL mesa rebuild: $1"; exit 1; }

# the Makefile runs build.sh even when the library exists, so that build.sh can decide
make -n -C "$root" opengl 2>/dev/null | grep -q 'third_party/mesa/build\.sh host' ||
    fail "make opengl does not run build.sh"

mkdir -p "$tmp/mesa/Mesa-7.8.2" "$tmp/mesa/obj/os4" "$tmp/bin"
cp -R "$root/third_party/mesa/build.sh" "$root/third_party/mesa/patches" "$tmp/mesa/"
ln -s "$root/third_party/mesa/MesaLib-7.8.2.tar.bz2" "$tmp/mesa/"
cat "$tmp"/mesa/patches/*.patch | cksum | cut -d' ' -f1 >"$tmp/mesa/Mesa-7.8.2/.bb-patches"
# like make, the stub leaves an existing library alone
cat >"$tmp/bin/make" <<'STUB'
#!/bin/sh
mkdir -p obj/host out/host
[ -f out/host/libOSMesa.a ] || echo "$CC" >out/host/libOSMesa.a
STUB
for c in cc-a cc-b; do printf '#!/bin/sh\necho %s\n' "$c" >"$tmp/bin/$c"; done
chmod +x "$tmp"/bin/*
build() { PATH="$tmp/bin:$PATH" CC="$1" sh "$tmp/mesa/build.sh" host >/dev/null || fail "build.sh failed with $1"; }
lib=$tmp/mesa/out/host/libOSMesa.a
touch "$tmp/mesa/obj/os4/keep"

build cc-a
[ "$(cat "$lib")" = cc-a ] || fail "first build"
touch "$tmp/mesa/obj/host/keep"
build cc-a
[ -f "$tmp/mesa/obj/host/keep" ] || fail "rebuilt although the compiler did not change"
build cc-b
[ "$(cat "$lib")" = cc-b ] || fail "kept the library of another compiler"
[ -f "$tmp/mesa/obj/os4/keep" ] || fail "removed the OS4 objects"
echo "mesa rebuild tests: all passed"
