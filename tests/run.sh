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

# install.sh is POSIX sh; package-manager formats only (no tarball).
check "install.sh sh -n" sh -n "$ROOT_DIR/install.sh"
check "no tarball shipping" bash -c "! grep -rn 'tarball' '$ROOT_DIR/scripts' '$ROOT_DIR/install.sh' '$ROOT_DIR/.github/workflows' 2>/dev/null | grep -q ."
check "package.sh validates deb" grep -q 'dpkg-deb --contents' "$ROOT_DIR/scripts/package.sh"
check "package.sh builds pacman pkg" grep -q 'build-pacman-pkg' "$ROOT_DIR/scripts/package.sh"
check "installer apt flat source" grep -q 'releases/latest/download' "$ROOT_DIR/install.sh"
check "installer auto-installs recommended tools" grep -q 'EXTRAS="git ripgrep fd termux-api"' "$ROOT_DIR/install.sh"
check "installer uses apt not pkg" bash -c "! grep -qE '^\s*pkg ' '$ROOT_DIR/install.sh'"
check "installer hosted on pages" grep -q 'jamesandrs.github.io/omp-termux/install.sh' "$ROOT_DIR/README.md"
# --browser is Camoufox-only: bd-loser opencode-bionic apt repo,
# fingerprint-verified key pinned via signed-by, no other browser.
check "installer camoufox repo url" grep -q 'https://bd-loser.github.io/opencode-bionic' "$ROOT_DIR/install.sh"
check "installer camoufox key fingerprint" grep -q '668F96651895B29277ADB5FC9439E5CB6EDA8600' "$ROOT_DIR/install.sh"
check "installer camoufox signed-by keyring" bash -c \
  "grep -q 'signed-by=' '$ROOT_DIR/install.sh' && grep -q 'etc/apt/keyrings/opencode-bionic.gpg' '$ROOT_DIR/install.sh'"
check "installer camoufox fingerprint via gnupg show-keys" grep -q -- '--show-keys' "$ROOT_DIR/install.sh"
check "installer installs camoufox package" grep -q 'apt install -y camoufox' "$ROOT_DIR/install.sh"
check "installer verifies camoufox-bin" grep -q 'opt/camoufox/camoufox-bin' "$ROOT_DIR/install.sh"
check "installer verifies camoufox --version" grep -q 'bin/camoufox" --version' "$ROOT_DIR/install.sh"
check "camoufox in README/pages/release-notes" bash -c \
  "grep -qi camoufox '$ROOT_DIR/README.md' && grep -qi camoufox '$ROOT_DIR/scripts/make-pages-index.sh' && grep -qi camoufox '$ROOT_DIR/scripts/release-notes.sh'"
check "no chromium in install.sh/README/pages/release-notes" bash -c \
  "! grep -qi chromium '$ROOT_DIR/install.sh' '$ROOT_DIR/README.md' '$ROOT_DIR/scripts/make-pages-index.sh' '$ROOT_DIR/scripts/release-notes.sh'"
# Mode matrix, host-testable: pacman + browser dies before platform
# checks (message, not the arm64/prefix error) and before any mutation.
check "installer --pacman --browser dies pre-platform" bash -c \
  "out=\$(PREFIX=/nonexistent/termux/prefix sh '$ROOT_DIR/install.sh' --pacman --browser 2>&1); rc=\$?; [[ \$rc -ne 0 && \$out == *'termux-pacman mode cannot'* && \$out == *Camoufox* ]]"
check "installer env pacman+browser dies pre-platform" bash -c \
  "out=\$(OMP_TERMUX_INSTALL_MODE=pacman OMP_TERMUX_BROWSER=1 PREFIX=/nonexistent/termux/prefix sh '$ROOT_DIR/install.sh' 2>&1); rc=\$?; [[ \$rc -ne 0 && \$out == *'termux-pacman mode cannot'* ]]"
check "installer --browser=chromium rejected" bash -c \
  "out=\$(PREFIX=/nonexistent/termux/prefix sh '$ROOT_DIR/install.sh' --browser=chromium 2>&1); rc=\$?; [[ \$rc -ne 0 && \$out == *'unknown argument'* ]]"
check "installer OMP_TERMUX_BROWSER must be 0 or 1" bash -c \
  "out=\$(OMP_TERMUX_BROWSER=yes PREFIX=/nonexistent/termux/prefix sh '$ROOT_DIR/install.sh' 2>&1); rc=\$?; [[ \$rc -ne 0 && \$out == *'OMP_TERMUX_BROWSER must be 0 or 1'* ]]"
check "installer --apt --browser passes browser validation" bash -c \
  "out=\$(PREFIX=/nonexistent/termux/prefix sh '$ROOT_DIR/install.sh' --apt --browser 2>&1); rc=\$?; [[ \$rc -ne 0 && \$out != *'termux-pacman mode cannot'* ]]"
browser_tmp="$(mktemp -d)"
mkdir -p "$browser_tmp/bin" "$browser_tmp/prefix/etc"
printf '#!/bin/sh\nexit 0\n' >"$browser_tmp/bin/pacman"
chmod +x "$browser_tmp/bin/pacman"
: >"$browser_tmp/prefix/etc/pacman.conf"
check "installer auto-pacman --browser dies pre-platform" bash -c \
  "out=\$(PATH='$browser_tmp/bin':\$PATH PREFIX='$browser_tmp/prefix' sh '$ROOT_DIR/install.sh' --browser 2>&1); rc=\$?; [[ \$rc -ne 0 && \$out == *'termux-pacman mode cannot'* ]]"
check "installer direct-on-pacman --browser dies pre-platform" bash -c \
  "out=\$(PATH='$browser_tmp/bin':\$PATH PREFIX='$browser_tmp/prefix' sh '$ROOT_DIR/install.sh' --direct --browser 2>&1); rc=\$?; [[ \$rc -ne 0 && \$out == *'termux-pacman mode cannot'* ]]"
check "installer pacman --browser made no apt mutation" bash -c \
  "[[ ! -e '$browser_tmp/prefix/etc/apt' ]]"
rm -rf "$browser_tmp"
check "pages workflow deploys installer only" grep -q 'upload-pages-artifact' "$ROOT_DIR/.github/workflows/pages.yml"
check "ndk pinned to r30 LTS" bash -c "source '$ROOT_DIR/scripts/lib/pins.sh'; [[ \$NDK_VERSION == r30 ]]"
# make-pages-index.sh writes a landing page listing the repo files.
pages_tmp="$(mktemp -d)"
echo dummy >"$pages_tmp/omp_0.0.0_aarch64.deb"
check "make-pages-index.sh generates landing page" bash -c \
  "bash '$ROOT_DIR/scripts/make-pages-index.sh' '$pages_tmp' 0.0.0 1 >/dev/null && grep -q 'jamesandrs.github.io/omp-termux/install.sh' '$pages_tmp/index.html' && grep -q 'releases/latest/download' '$pages_tmp/index.html'"
rm -rf "$pages_tmp"

# check-upstream.sh with mocked API responses (no network).
mock="$(mktemp -d)"
echo '{"tag_name":"v0.0.1"}' >"$mock/old.json"
check "check-upstream: no downgrade" bash -c \
  "UPSTREAM_RELEASE_JSON='$mock/old.json' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/check-upstream.sh' | grep -q update_available=false"
echo '{"tag_name":"v99.0.0"}' >"$mock/new.json"
check "check-upstream: newer detected" bash -c \
  "UPSTREAM_RELEASE_JSON='$mock/new.json' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/check-upstream.sh' | grep -q update_available=true"
check "resolve-upstream: latest version+commit" bash -c \
  "UPSTREAM_RELEASE_JSON='$mock/new.json' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/resolve-upstream.sh' | grep -qx 'OMP_VERSION=99.0.0'"
check "resolve-upstream: tag leg beats stale release" bash -c \
  "UPSTREAM_RELEASE_JSON='$mock/old.json' UPSTREAM_TAGS='v0.0.1 v2.0.0' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/resolve-upstream.sh' | grep -qx 'OMP_VERSION=2.0.0'"
check "check-upstream: current is our release, not pin" bash -c \
  "CURRENT_VERSION=99.0.0 UPSTREAM_RELEASE_JSON='$mock/new.json' UPSTREAM_TAG_COMMIT=0123456789abcdef0123456789abcdef01234567 bash '$ROOT_DIR/scripts/check-upstream.sh' | grep -q update_available=false"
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
    check "make-apt-repo builds flat indices" bash -c \
      "bash '$ROOT_DIR/scripts/make-apt-repo.sh' '$apt_tmp/dist' >/dev/null && grep -qx 'Filename: omp_1.2.3_aarch64.deb' '$apt_tmp/dist/Packages' && grep -q '^Architectures: aarch64' '$apt_tmp/dist/Release' && test -s '$apt_tmp/dist/Packages.gz'"
    check "make-apt-repo is idempotent" bash -c \
      "bash '$ROOT_DIR/scripts/make-apt-repo.sh' '$apt_tmp/dist' >/dev/null && grep -qc 'Package: omp' '$apt_tmp/dist/Packages'"
    # Pacman package from a dummy payload: exact size, valid xz archive.
    if command -v xz >/dev/null 2>&1; then
      printf 'dummy-omp-payload-0123456789' >"$apt_tmp/omp-bin"
      check "build-pacman-pkg valid archive + exact size" bash -c \
        "OMP_VERSION=1.2.3 PKGREL=1 bash '$ROOT_DIR/scripts/build-pacman-pkg.sh' '$apt_tmp/omp-bin' '$apt_tmp/dist/omp-1.2.3-1-aarch64.pkg.tar.xz' >/dev/null && xz -t '$apt_tmp/dist/omp-1.2.3-1-aarch64.pkg.tar.xz' && tar -tJf '$apt_tmp/dist/omp-1.2.3-1-aarch64.pkg.tar.xz' | grep -qx 'data/data/com.termux/files/usr/bin/omp' && tar -xJOf '$apt_tmp/dist/omp-1.2.3-1-aarch64.pkg.tar.xz' .PKGINFO | grep -qx 'size = 28'"
      check "make-repos builds flat apt+pacman indices, hashes verify" bash -c \
        "bash '$ROOT_DIR/scripts/make-repos.sh' '$apt_tmp/dist' >/dev/null && python3 '$ROOT_DIR/tests/validate-repos.py' '$apt_tmp/dist'"
    else
      echo "skip pacman pkg (no xz)"
    fi
  else
    echo "skip make-apt-repo (dummy deb build failed)"
  fi
  rm -rf "$apt_tmp"
else
  echo "skip make-apt-repo (no dpkg-deb)"
fi

# release-notes.sh generates categorized notes (no network).
notes_tmp="$(mktemp -d)"
mkdir -p "$notes_tmp/dist"
echo dummy >"$notes_tmp/dist/SHA256SUMS"
check "release-notes.sh generates categorized notes" bash -c \
  "RELEASE_TAG=v0.0.0-termux.1 VERSION=0.0.0 PKGREL=1 PRODUCT=omp PKG_NAME=omp UPSTREAM_NAME=oh-my-pi UPSTREAM_REPO=can1357/oh-my-pi DIST_DIR='$notes_tmp/dist' OUTPUT='$notes_tmp/notes.md' bash '$ROOT_DIR/scripts/release-notes.sh' >/dev/null && grep -q \"What's changed\" '$notes_tmp/notes.md' && grep -q 'Upstream updated' '$notes_tmp/notes.md' && grep -q '## Install' '$notes_tmp/notes.md' && grep -q '## Assets' '$notes_tmp/notes.md'"
rm -rf "$notes_tmp"

[[ $fail -eq 0 ]] && echo "all tests passed" || echo "some tests FAILED"
exit $fail
