#!/data/data/com.termux/files/usr/bin/sh
# install.sh — install omp-termux into Termux ($PREFIX/bin/omp).
#
#   curl -fsSL https://raw.githubusercontent.com/jamesandrs/omp-termux/main/install.sh | sh
#
# Env: OMP_TERMUX_VERSION=<x.y.z[-n]> pins a release (default: latest).
set -eu

REPO="jamesandrs/omp-termux"
PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"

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
command -v curl >/dev/null 2>&1 || die "curl is required: pkg install curl"

version="${OMP_TERMUX_VERSION:-}"
if [ -z "$version" ]; then
  # Resolve the latest release tag (v<omp-version>-termux.<n>) via the
  # redirect target of /releases/latest — no API token, no jq.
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
# PKGREL>1 releases encode the revision in the asset name; try exact first.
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
"$PREFIX/bin/omp" --version || die "installed omp failed to run — please report with tools/probe-device.sh output"
printf 'Recommended: pkg install git ripgrep fd termux-api\n'
