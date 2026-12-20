#!/usr/bin/env bash
set -euo pipefail
# package.sh — package $ARTIFACT_DIR/omp as the two Termux package
# formats under $DIST_DIR, with SHA256SUMS:
#
#   omp_<ver>_aarch64.deb                  (apt/pkg)
#   omp-<ver>-<pkgrel>-aarch64.pkg.tar.xz  (termux-pacman)
#
# Package-manager formats only. Both install $PREFIX/bin/omp, zero glibc runtime
# dependencies, Android API >= 28. Both archives are validated before
# shipping (dpkg-deb --info/--contents; xz -t + .PKGINFO size gate).
source "$(dirname "$0")/lib/common.sh"

bin="$ARTIFACT_DIR/omp"
[[ -x "$bin" ]] || die "built binary missing: $bin (run scripts/build.sh)"
"$ROOT_DIR/scripts/verify-artifact.sh" "$bin"
require_cmd dpkg-deb

mkdir -p "$DIST_DIR"
version_suffix="$OMP_VERSION"
[[ "$PKGREL" != "1" ]] && version_suffix="$OMP_VERSION-$PKGREL"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT

# --- Termux .deb (apt/pkg) ---
deb_root="$stage/deb"
mkdir -p "$deb_root/DEBIAN" "$deb_root$TERMUX_PREFIX/bin"
install -m755 "$bin" "$deb_root$TERMUX_PREFIX/bin/omp"
installed_kb=$(( ($(stat -c%s "$bin" 2>/dev/null || stat -f%z "$bin") + 1023) / 1024 ))
cat >"$deb_root/DEBIAN/control" <<EOF
Package: $PKG_NAME
Version: $version_suffix
Architecture: aarch64
Maintainer: $MAINTAINER
Section: utils
Priority: optional
Installed-Size: $installed_kb
Depends:
Recommends: git, ripgrep, fd, termux-api
Description: oh-my-pi (omp) AI coding agent, native bionic build for Termux.
 Zero glibc dependencies; requires Android API >= $ANDROID_API (Android 9+).
 Built from oh-my-pi $OMP_VERSION by omp-termux.
EOF
deb="$DIST_DIR/${PKG_NAME}_${version_suffix}_aarch64.deb"
# xz -9 extreme instead of the runner's zstd default: same payload,
# several MB smaller (pacman xz package proved it). Costs CI CPU
# (single-threaded xz) and ~65 MB RAM to decompress on device.
dpkg-deb --build -Zxz -z9 -Sextreme --root-owner-group "$deb_root" "$deb" >/dev/null
# Validation gate: a broken archive must never ship.
dpkg-deb --info "$deb" >/dev/null || die "built .deb failed dpkg-deb --info: $deb"
dpkg-deb --contents "$deb" >/dev/null || die "built .deb failed dpkg-deb --contents: $deb"
log "deb: $deb"

# --- termux-pacman package ---
pacman_pkg="$DIST_DIR/${PKG_NAME}-$OMP_VERSION-$PKGREL-aarch64.pkg.tar.xz"
"$ROOT_DIR/scripts/build-pacman-pkg.sh" "$bin" "$pacman_pkg"

(cd "$DIST_DIR" && sha256sum "$(basename "$deb")" "$(basename "$pacman_pkg")" > SHA256SUMS)
log "checksums: $DIST_DIR/SHA256SUMS"
cat "$DIST_DIR/SHA256SUMS"
