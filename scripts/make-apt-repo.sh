#!/usr/bin/env bash
set -euo pipefail
# make-apt-repo.sh <dist-dir> <output-dir>
#
# Build (or update) the omp-termux APT repository in <output-dir>, laid
# out for static hosting on GitHub Pages:
#
#   pool/main/o/omp/omp_<version>_aarch64.deb   (accumulates across runs)
#   dists/stable/main/binary-aarch64/Packages{,.gz}
#   dists/stable/Release
#
# New .deb files are copied from <dist-dir> into the pool; indices are
# regenerated from EVERY .deb already in the pool, so publishing a new
# version never drops older ones. The termux-pacman repo lives on the
# same site under pacman/ (scripts/make-pacman-repo.sh); make-repos.sh
# generates both.
#
# The repo is unsigned; clients use `trusted=yes` (see install.sh).
# Integrity comes from HTTPS transport plus the per-package MD5/SHA256
# hashes in the Packages index, which apt verifies on download.
source "$(dirname "$0")/lib/common.sh"

dist_dir="${1:-}"
out_dir="${2:-}"
[[ -n "$dist_dir" && -n "$out_dir" ]] || die "usage: make-apt-repo.sh <dist-dir> <output-dir>"
[[ -d "$dist_dir" ]] || die "dist dir not found: $dist_dir"
require_cmd dpkg-deb
require_cmd gzip

pool_dir="$out_dir/pool/main/o/omp"
index_dir="$out_dir/dists/stable/main/binary-aarch64"
mkdir -p "$pool_dir" "$index_dir"

shopt -s nullglob
new_debs=("$dist_dir"/*.deb)
[[ ${#new_debs[@]} -ge 1 ]] || die "no .deb files in $dist_dir"
for deb in "${new_debs[@]}"; do
  # Fail loud on a broken archive: never publish an invalid .deb.
  dpkg-deb --info "$deb" >/dev/null || die "invalid .deb (dpkg-deb --info failed): $deb"
  dpkg-deb --contents "$deb" >/dev/null || die "invalid .deb (dpkg-deb --contents failed): $deb"
  arch="$(dpkg-deb -f "$deb" Architecture)"
  [[ "$arch" == "aarch64" ]] || die "wrong architecture in $deb: $arch (want aarch64)"
  cp -f "$deb" "$pool_dir/"
  log "pool: $(basename "$deb")"
done

pool_debs=("$pool_dir"/*.deb)
[[ ${#pool_debs[@]} -ge 1 ]] || die "pool is empty: $pool_dir"
# Oldest first so the index reads chronologically by version.
IFS=$'\n' pool_debs=($(printf '%s\n' "${pool_debs[@]}" | sort -V))
unset IFS

packages="$index_dir/Packages"
: >"$packages"
for deb in "${pool_debs[@]}"; do
  dpkg-deb --info "$deb" >/dev/null || die "invalid .deb in pool: $deb"
  for field in Package Version Architecture Maintainer Section Priority \
               Installed-Size Depends Recommends Description; do
    value="$(dpkg-deb -f "$deb" "$field" 2>/dev/null || true)"
    [[ -n "$value" ]] || continue
    # Multi-line fields (Description) keep their continuation lines.
    printf '%s: %s\n' "$field" "$value" >>"$packages"
  done
  printf 'Filename: pool/main/o/omp/%s\n' "$(basename "$deb")" >>"$packages"
  printf 'Size: %s\n' "$(stat -c%s "$deb")" >>"$packages"
  printf 'MD5sum: %s\n' "$(md5sum "$deb" | cut -d' ' -f1)" >>"$packages"
  printf 'SHA256: %s\n' "$(sha256_of "$deb")" >>"$packages"
  printf '\n' >>"$packages"
done
gzip -9 -n -c "$packages" >"$packages.gz"

release="$out_dir/dists/stable/Release"
{
  echo "Origin: omp-termux"
  echo "Label: omp-termux"
  echo "Suite: stable"
  echo "Codename: stable"
  echo "Date: $(date -u '+%a, %d %b %Y %H:%M:%S UTC')"
  echo "Architectures: aarch64"
  echo "Components: main"
  echo "Description: oh-my-pi (omp) native bionic build for Termux (Android arm64)"
  echo "MD5Sum:"
  for f in main/binary-aarch64/Packages main/binary-aarch64/Packages.gz; do
    printf ' %s %s %s\n' "$(md5sum "$out_dir/dists/stable/$f" | cut -d' ' -f1)" \
      "$(stat -c%s "$out_dir/dists/stable/$f")" "$f"
  done
  echo "SHA256:"
  for f in main/binary-aarch64/Packages main/binary-aarch64/Packages.gz; do
    printf ' %s %s %s\n' "$(sha256_of "$out_dir/dists/stable/$f")" \
      "$(stat -c%s "$out_dir/dists/stable/$f")" "$f"
  done
} >"$release"

# GitHub Pages: serve files verbatim, no Jekyll processing.
touch "$out_dir/.nojekyll"
log "apt repo ready: $out_dir (${#pool_debs[@]} package(s) in pool)"
