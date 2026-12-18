#!/usr/bin/env bash
set -euo pipefail
# package.sh — package $ARTIFACT_DIR/omp as a Termux .deb and a plain
# tarball under $DIST_DIR, with SHA256SUMS. The .deb layout mirrors
# opencode-termux's native package: binary at $PREFIX/bin/omp, no glibc
# runtime dependencies, Android API >= 28.
source "$(dirname "$0")/lib/common.sh"

bin="$ARTIFACT_DIR/omp"
[[ -x "$bin" ]] || die "built binary missing: $bin (run scripts/build.sh)"
"$ROOT_DIR/scripts/verify-artifact.sh" "$bin"

mkdir -p "$DIST_DIR"
version_suffix="$OMP_VERSION"
[[ "$PKGREL" != "1" ]] && version_suffix="$OMP_VERSION-$PKGREL"

# --- tarball (install.sh consumes this) ---
tarball="$DIST_DIR/omp-termux_${version_suffix}_aarch64.tar.gz"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/bin"
install -m755 "$bin" "$stage/bin/omp"
[[ -f "$ARTIFACT_DIR/build.json" ]] && install -m644 "$ARTIFACT_DIR/build.json" "$stage/build.json"
tar -czf "$tarball" -C "$stage" .
log "tarball: $tarball"

# --- Termux .deb ---
if command -v dpkg-deb >/dev/null 2>&1; then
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
  dpkg-deb --build --root-owner-group "$deb_root" "$deb" >/dev/null
  # Validation gate: a broken archive must never ship. (No pacman
  # package exists in this project — apt/.deb + tarball only.)
  dpkg-deb --info "$deb" >/dev/null || die "built .deb failed dpkg-deb --info: $deb"
  dpkg-deb --contents "$deb" >/dev/null || die "built .deb failed dpkg-deb --contents: $deb"
  log "deb: $deb"
else
  warn "dpkg-deb not found — skipping .deb (tarball still produced)"
fi

(cd "$DIST_DIR" && sha256sum omp-termux_*_aarch64.tar.gz ${PKG_NAME}_*_aarch64.deb 2>/dev/null > SHA256SUMS || true)
log "checksums: $DIST_DIR/SHA256SUMS"
cat "$DIST_DIR/SHA256SUMS"
