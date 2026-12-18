#!/usr/bin/env bash
set -uo pipefail
# tests/run.sh — shell unit tests. No upstream tree, no network.
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
fail=0
ok()   { printf 'ok   %s\n' "$1"; }
bad()  { printf 'FAIL %s\n' "$1"; fail=1; }
check() { # check <name> <cmd...>
  local name="$1"; shift
  if "$@" >/dev/null 2>&1; then ok "$name"; else bad "$name"; fi
}

# Pins parse and carry the contract values.
check "pins.sh sources" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'"
check "pin: omp version set" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'; [[ -n \$OMP_VERSION && -n \$OMP_COMMIT ]]"
check "pin: rust target is android arm64" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'; [[ \$RUST_TARGET == aarch64-linux-android ]]"
check "pin: android api >= 28" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'; [[ \$ANDROID_API -ge 28 ]]"

# Every script parses.
for s in "$ROOT_DIR"/scripts/*.sh "$ROOT_DIR"/scripts/lib/*.sh "$ROOT_DIR"/tools/*.sh "$ROOT_DIR"/install.sh; do
  check "bash -n $(basename "$s")" bash -n "$s"
done

# Patch series is non-empty and each patch has a README row.
shopt -s nullglob
patches=("$ROOT_DIR"/patches/*.patch)
[[ ${#patches[@]} -ge 1 ]] && ok "patch series non-empty" || bad "patch series non-empty"
for p in "${patches[@]}"; do
  check "patch documented: $(basename "$p")" grep -q "$(basename "$p")" "$ROOT_DIR/patches/README.md"
  check "patch has diff header: $(basename "$p")" grep -q '^diff --git' "$p"
done

# verify-artifact rejects a host (glibc / wrong-arch) binary and junk.
check "verify rejects /bin/true" bash -c "! '$ROOT_DIR/scripts/verify-artifact.sh' /bin/true"
tmp="$(mktemp)"; echo "not an elf" >"$tmp"
check "verify rejects non-ELF" bash -c "! '$ROOT_DIR/scripts/verify-artifact.sh' '$tmp'"
rm -f "$tmp"
check "verify rejects missing file" bash -c "! '$ROOT_DIR/scripts/verify-artifact.sh' /nonexistent/omp"

# install.sh refuses non-Termux (this host has no Termux prefix).
check "install.sh refuses non-Termux host" bash -c \
  "! PREFIX=/nonexistent/termux/prefix sh '$ROOT_DIR/install.sh'"

# compile-binary.ts parses under bun (syntax only; imports are dynamic).
if command -v bun >/dev/null 2>&1; then
  check "compile-binary.ts parses" bun build "$ROOT_DIR/scripts/compile-binary.ts" --target=bun --outfile=/dev/null
fi

[[ $fail -eq 0 ]] && echo "all tests passed" || echo "some tests FAILED"
exit $fail
