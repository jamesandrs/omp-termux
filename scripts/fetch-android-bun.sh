#!/usr/bin/env bash
set -euo pipefail
# fetch-android-bun.sh — download the official Android (bionic) Bun build.
# This binary becomes the embedded runtime of the compiled omp executable
# (Bun.build compile.executablePath), so its version must match the host
# Bun that bundles the JS (see BUN_VERSION in scripts/lib/pins.sh).
source "$(dirname "$0")/lib/common.sh"

require_cmd curl
require_cmd unzip

dest_dir="$BUILD_DIR/android-bun/bun-$BUN_VERSION"
dest="$dest_dir/bun"
if [[ -x "$dest" ]]; then
  log "android bun already present: $dest"
  echo "$dest"
  exit 0
fi

url="https://github.com/oven-sh/bun/releases/download/bun-v${BUN_VERSION}/bun-linux-aarch64-android.zip"
zip="$BUILD_DIR/android-bun/bun-linux-aarch64-android-$BUN_VERSION.zip"
mkdir -p "$dest_dir" "$(dirname "$zip")"
log "downloading $url"
curl -fsSL "$url" -o "$zip" || die "failed to download Android Bun $BUN_VERSION from $url"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
unzip -qo "$zip" -d "$tmp"
found="$(find "$tmp" -name bun -type f | head -1)"
[[ -n "$found" ]] || die "bun binary not found inside $zip"
cp "$found" "$dest"
chmod +x "$dest"
log "android bun ready: $dest"
echo "$dest"
