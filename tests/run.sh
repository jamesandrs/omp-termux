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

# install.sh is POSIX sh and apt-only (no pacman anywhere in the repo).
check "install.sh sh -n" sh -n "$ROOT_DIR/install.sh"
check "no pacman package" bash -c "! grep -ri 'pacman' '$ROOT_DIR/scripts' '$ROOT_DIR/install.sh' '$ROOT_DIR/.github' 2>/dev/null | grep -vi 'no pacman' | grep -q ." 
check "package.sh validates deb" grep -q 'dpkg-deb --contents' "$ROOT_DIR/scripts/package.sh"

# check-upstream.sh with mocked API responses (no network).
mock="$(mktemp -d)"
echo '{"tag_name":"v0.0.1"}' >"$mock/old.json"
check "check-upstream: no downgrade" bash -c \
  "UPSTREAM_RELEASE_JSON='$mock/old.json' bash '$ROOT_DIR/scripts/check-upstream.sh' | grep -q update_available=false"
echo '{"tag_name":"v99.0.0"}' >"$mock/new.json"
check "check-upstream: newer detected" bash -c \
  "UPSTREAM_RELEASE_JSON='$mock/new.json' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/check-upstream.sh' | grep -q update_available=true"
rm -rf "$mock"

# make-apt-repo.sh with a dummy .deb (skips gracefully without dpkg-deb).
if command -v dpkg-deb >/dev/null 2>&1; then
  apt_tmp="$(mktemp -d)"
  mkdir -p "$apt_tmp/root/DEBIAN" "$apt_tmp/root/data/data/com.termux/files/usr/bin" "$apt_tmp/dist"
  chmod 755 "$apt_tmp/root" "$apt_tmp/root/DEBIAN"
  printf '#!/bin/sh\necho omp/test\n' >"$apt_tmp/root/data/data/com.termux/files/usr/bin/omp"
  chmod +x "$apt_tmp/root/data/data/com.termux/files/usr/bin/omp"
  cat >"$apt_tmp/root/DEBIAN/control" <<'EOF'
Package: omp
Version: 1.2.3
Architecture: aarch64
Maintainer: test
Description: dummy
EOF
  if dpkg-deb --build --root-owner-group "$apt_tmp/root" "$apt_tmp/dist/omp_1.2.3_aarch64.deb" >/dev/null 2>&1; then
    check "make-apt-repo builds indices" bash -c \
      "bash '$ROOT_DIR/scripts/make-apt-repo.sh' '$apt_tmp/dist' '$apt_tmp/repo' >/dev/null && grep -q 'Filename: pool/main/o/omp/omp_1.2.3_aarch64.deb' '$apt_tmp/repo/dists/stable/main/binary-aarch64/Packages' && grep -q '^Suite: stable' '$apt_tmp/repo/dists/stable/Release' && test -s '$apt_tmp/repo/dists/stable/main/binary-aarch64/Packages.gz'"
    check "make-apt-repo accumulates pool" bash -c \
      "bash '$ROOT_DIR/scripts/make-apt-repo.sh' '$apt_tmp/dist' '$apt_tmp/repo' >/dev/null && grep -qc 'Package: omp' '$apt_tmp/repo/dists/stable/main/binary-aarch64/Packages'"
  else
    echo "skip make-apt-repo (dummy deb build failed)"
  fi
  rm -rf "$apt_tmp"
else
  echo "skip make-apt-repo (no dpkg-deb)"
fi

[[ $fail -eq 0 ]] && echo "all tests passed" || echo "some tests FAILED"
exit $fail
