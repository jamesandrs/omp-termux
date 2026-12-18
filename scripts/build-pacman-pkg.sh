#!/usr/bin/env bash
set -euo pipefail
# build-pacman-pkg.sh <binary> <outfile.pkg.tar.xz>
#
# Build a termux-pacman package manually (no makepkg on the CI runner).
# Layout follows the termux-pacman official absolute form (see
# opencode-termux packing/pacman/PKGBUILD.native): payload members are
# `data/data/com.termux/files/usr/...` with NO leading slash, RootDir
# falls back to /.
#
# The invalid-archive / disk-limit failures seen in other Termux pacman
# packages come from malformed archives or a wrong `size` in .PKGINFO;
# here size is the exact payload byte count and the finished archive is
# validated (xz -t, member listing, size field) before it can ship.
source "$(dirname "$0")/lib/common.sh"

bin="${1:-}"
out="${2:-}"
[[ -n "$bin" && -n "$out" ]] || die "usage: build-pacman-pkg.sh <binary> <outfile.pkg.tar.xz>"
[[ -f "$bin" ]] || die "binary not found: $bin"
require_cmd tar
require_cmd xz

payload_rel="data/data/com.termux/files/usr/bin/omp"
size_bytes="$(stat -c%s "$bin" 2>/dev/null || stat -f%z "$bin")"
builddate="${SOURCE_DATE_EPOCH:-$(date +%s)}"

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/$(dirname "$payload_rel")"
install -m755 "$bin" "$stage/$payload_rel"
cat >"$stage/.PKGINFO" <<EOF
pkgname = $PKG_NAME
pkgbase = $PKG_NAME
pkgver = $OMP_VERSION-$PKGREL
pkgdesc = oh-my-pi (omp) AI coding agent, native bionic build for Termux (zero glibc dependencies, Android API >= $ANDROID_API)
url = https://github.com/jamesandrs/omp-termux
builddate = $builddate
packager = $MAINTAINER
size = $size_bytes
arch = aarch64
license = MIT
optdepend = git: version control integration
optdepend = ripgrep: fast code search
optdepend = fd: fast file finding
optdepend = termux-api: clipboard integration via Termux:API
EOF

mkdir -p "$(dirname "$out")"
# Deterministic-ish: sorted members, root ownership, fixed mtime.
tar --sort=name --owner=0 --group=0 --numeric-owner \
  --mtime="@$builddate" -cJf "$out" -C "$stage" .PKGINFO "$payload_rel"

# --- validation gate: a broken archive must never ship ---
xz -t "$out" || die "pacman package failed xz -t: $out"
listing="$(tar -tJf "$out")"
grep -qx '.PKGINFO' <<<"$listing" || die "pacman package missing .PKGINFO: $out"
grep -qx "$payload_rel" <<<"$listing" \
  || die "pacman package missing payload $payload_rel: $out"
pkginfo="$(tar -xJOf "$out" .PKGINFO)"
grep -qx "size = $size_bytes" <<<"$pkginfo" \
  || die ".PKGINFO size mismatch (want exactly $size_bytes payload bytes): $out"
grep -qx 'arch = aarch64' <<<"$pkginfo" || die ".PKGINFO arch is not aarch64: $out"
grep -qx "pkgver = $OMP_VERSION-$PKGREL" <<<"$pkginfo" \
  || die ".PKGINFO pkgver mismatch: $out"
log "pacman pkg: $out (payload $size_bytes bytes)"
