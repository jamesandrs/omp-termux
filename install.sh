#!/data/data/com.termux/files/usr/bin/sh
# install.sh — install omp-termux into Termux.
#
#   curl -fsSL https://raw.githubusercontent.com/jamesandrs/omp-termux/main/install.sh | sh
#
# Primary mode (default): register the omp-termux APT repository as a
# single pkg/apt source and install with pkg, so upgrades are just
# `pkg upgrade omp`. There is exactly one source — apt only, no pacman
# package exists in this project, by design.
#
#   --tarball   fallback: download the release tarball, verify SHA-256,
#               install $PREFIX/bin/omp directly (no apt source)
#
# Env: OMP_TERMUX_VERSION=<x.y.z>   pin a version (apt: omp=<version>)
#      OMP_TERMUX_APT_REPO=<url>    override the APT repo base URL
#      OMP_TERMUX_INSTALL_MODE=apt|tarball
set -eu

REPO="jamesandrs/omp-termux"
PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
APT_REPO="${OMP_TERMUX_APT_REPO:-https://jamesandrs.github.io/omp-termux}"
MODE="${OMP_TERMUX_INSTALL_MODE:-apt}"
case "${1:-}" in
  --tarball) MODE="tarball" ;;
  --apt|"") ;;
  *) printf 'Error: unknown argument: %s (want --apt or --tarball)\n' "$1" >&2; exit 1 ;;
esac

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

# Termux-only: refuse anywhere else instead of dropping a bionic binary
# onto a glibc system (or vice versa).
case "$(uname -s)" in
  Linux) ;;
  *) die "omp-termux only supports Termux on Android (uname -s: $(uname -s))" ;;
esac
case "$(uname -m)" in
  aarch64|arm64) ;;
  *) die "omp-termux is arm64-only (uname -m: $(uname -m))" ;;
esac
[ -d "$PREFIX/bin" ] || die "Termux prefix not found: $PREFIX (is this Termux?)"

if [ "$MODE" = "apt" ]; then
  command -v pkg >/dev/null 2>&1 || die "pkg not found — is this Termux?"
  sources_dir="$PREFIX/etc/apt/sources.list.d"
  mkdir -p "$sources_dir"
  # trusted=yes: the repo is unsigned (no GPG key to manage on-device).
  # Integrity still comes from HTTPS transport plus the per-package
  # MD5/SHA256 hashes in the Packages index, which apt verifies.
  printf 'deb [trusted=yes arch=aarch64] %s stable main\n' "$APT_REPO" \
    > "$sources_dir/omp-termux.list"
  printf '==> apt source: %s\n' "$sources_dir/omp-termux.list"
  pkg update
  if [ -n "${OMP_TERMUX_VERSION:-}" ]; then
    pkg install -y "omp=$OMP_TERMUX_VERSION"
  else
    pkg install -y omp
  fi
else
  command -v curl >/dev/null 2>&1 || die "curl is required: pkg install curl"
  version="${OMP_TERMUX_VERSION:-}"
  if [ -z "$version" ]; then
    latest_url="$(curl -fsSLI -o /dev/null -w '%{url_effective}' \
      "https://github.com/$REPO/releases/latest")" \
      || die "could not resolve latest $REPO release (none published yet?)"
    tag="${latest_url##*/}"
    version="${tag#v}"
    version="${version%-termux.*}"
    [ -n "$version" ] && [ "$version" != "$tag" ] || die "unexpected release tag: $tag"
  fi
  asset="omp-termux_${version}_aarch64.tar.gz"
  base="https://github.com/$REPO/releases/download/v${version}-termux.1"
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  printf '==> downloading %s %s\n' "$REPO" "$version"
  curl -fsSL "$base/$asset" -o "$tmp/$asset" \
    || die "download failed: $base/$asset"
  curl -fsSL "$base/SHA256SUMS" -o "$tmp/SHA256SUMS" \
    || die "download failed: $base/SHA256SUMS"
  expected="$(grep " $asset\$" "$tmp/SHA256SUMS" | cut -d' ' -f1 || true)"
  [ -n "$expected" ] || die "$asset not listed in SHA256SUMS"
  actual="$(sha256sum "$tmp/$asset" | cut -d' ' -f1)"
  [ "$actual" = "$expected" ] || die "SHA-256 mismatch for $asset (want $expected, got $actual)"
  tar -xzf "$tmp/$asset" -C "$tmp"
  [ -f "$tmp/bin/omp" ] || die "release tarball has no bin/omp"
  install -m755 "$tmp/bin/omp" "$PREFIX/bin/omp"
  printf '==> installed: %s\n' "$PREFIX/bin/omp"
fi

"$PREFIX/bin/omp" --version \
  || die "installed omp failed to run — please report with tools/probe-device.sh output"
printf 'Recommended: pkg install git ripgrep fd termux-api\n'
printf 'Upgrade later with: pkg upgrade omp\n'
