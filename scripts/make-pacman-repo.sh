#!/usr/bin/env bash
set -euo pipefail
# make-pacman-repo.sh <dist-dir> <output-dir>
#
# Build (or update) the omp-termux termux-pacman repository under
# <output-dir>/pacman/aarch64/, for static hosting on the same GitHub
# Pages site as the APT repo:
#
#   pacman/aarch64/omp-<ver>-<rel>-aarch64.pkg.tar.xz   (accumulates)
#   pacman/aarch64/omp-termux.db.tar.gz   sync db (desc entries)
#   pacman/aarch64/omp-termux.db          copy (pacman tries both)
#   pacman/aarch64/omp-termux.files.tar.gz / .files
#
# Clients (install.sh writes this into $PREFIX/etc/pacman.conf):
#   [omp-termux]
#   SigLevel = Optional TrustAll
#   Server = https://jamesandrs.github.io/omp-termux/pacman/$arch
#
# Unsigned repo: SigLevel TrustAll, integrity from HTTPS plus the
# SHA256 in each desc entry, which pacman verifies on download.
source "$(dirname "$0")/lib/common.sh"

dist_dir="${1:-}"
out_dir="${2:-}"
[[ -n "$dist_dir" && -n "$out_dir" ]] || die "usage: make-pacman-repo.sh <dist-dir> <output-dir>"
[[ -d "$dist_dir" ]] || die "dist dir not found: $dist_dir"
require_cmd tar
require_cmd xz

repo_dir="$out_dir/pacman/aarch64"
mkdir -p "$repo_dir"

shopt -s nullglob
new_pkgs=("$dist_dir"/*.pkg.tar.xz)
[[ ${#new_pkgs[@]} -ge 1 ]] || die "no .pkg.tar.xz files in $dist_dir"
for pkg in "${new_pkgs[@]}"; do
  xz -t "$pkg" || die "invalid pacman package (xz -t failed): $pkg"
  tar -tJf "$pkg" | grep -qx '.PKGINFO' \
    || die "invalid pacman package (no .PKGINFO): $pkg"
  cp -f "$pkg" "$repo_dir/"
  log "pacman repo: $(basename "$pkg")"
done

pool_pkgs=("$repo_dir"/*.pkg.tar.xz)
[[ ${#pool_pkgs[@]} -ge 1 ]] || die "pacman repo is empty: $repo_dir"
IFS=$'\n' pool_pkgs=($(printf '%s\n' "${pool_pkgs[@]}" | sort -V))
unset IFS

# Field from .PKGINFO: pkginfo_field <pkginfo-text> <key>
pkginfo_field() {
  sed -n "s/^$2 = //p" <<<"$1" | head -n1
}

db_stage="$(mktemp -d)"
trap 'rm -rf "$db_stage"' EXIT
mkdir -p "$db_stage/db" "$db_stage/files"
for pkg in "${pool_pkgs[@]}"; do
  pkginfo="$(tar -xJOf "$pkg" .PKGINFO)" \
    || die "cannot read .PKGINFO from $pkg"
  name="$(pkginfo_field "$pkginfo" pkgname)"
  ver="$(pkginfo_field "$pkginfo" pkgver)"
  desc="$(pkginfo_field "$pkginfo" pkgdesc)"
  arch="$(pkginfo_field "$pkginfo" arch)"
  isize="$(pkginfo_field "$pkginfo" size)"
  url="$(pkginfo_field "$pkginfo" url)"
  license="$(pkginfo_field "$pkginfo" license)"
  builddate="$(pkginfo_field "$pkginfo" builddate)"
  packager="$(pkginfo_field "$pkginfo" packager)"
  [[ -n "$name" && -n "$ver" && -n "$isize" ]] \
    || die "incomplete .PKGINFO in $pkg"
  [[ "$arch" == "aarch64" ]] || die "wrong arch in $pkg: $arch (want aarch64)"
  entry="$db_stage/db/$name-$ver"
  mkdir -p "$entry"
  {
    printf '%%FILENAME%%\n%s\n\n' "$(basename "$pkg")"
    printf '%%NAME%%\n%s\n\n' "$name"
    printf '%%BASE%%\n%s\n\n' "$name"
    printf '%%VERSION%%\n%s\n\n' "$ver"
    printf '%%DESC%%\n%s\n\n' "$desc"
    printf '%%GROUPS%%\n\n'
    printf '%%CSIZE%%\n%s\n\n' "$(stat -c%s "$pkg")"
    printf '%%ISIZE%%\n%s\n\n' "$isize"
    printf '%%SHA256SUM%%\n%s\n\n' "$(sha256_of "$pkg")"
    printf '%%URL%%\n%s\n\n' "$url"
    printf '%%LICENSE%%\n%s\n\n' "$license"
    printf '%%ARCH%%\n%s\n\n' "$arch"
    printf '%%BUILDDATE%%\n%s\n\n' "$builddate"
    printf '%%PACKAGER%%\n%s\n\n' "$packager"
    optdepends="$(sed -n 's/^optdepend = //p' <<<"$pkginfo")"
    if [[ -n "$optdepends" ]]; then
      printf '%%OPTDEPENDS%%\n%s\n\n' "$optdepends"
    fi
  } >"$entry/desc"
  fentry="$db_stage/files/$name-$ver"
  mkdir -p "$fentry"
  cp "$entry/desc" "$fentry/desc"
  {
    printf '%%FILES%%\n'
    tar -tJf "$pkg" | grep -v '^\.' | sort
    printf '\n'
  } >"$fentry/files"
done

(cd "$db_stage/db" && tar --sort=name --owner=0 --group=0 --numeric-owner \
  -czf "$repo_dir/omp-termux.db.tar.gz" omp-*)
cp -f "$repo_dir/omp-termux.db.tar.gz" "$repo_dir/omp-termux.db"
(cd "$db_stage/files" && tar --sort=name --owner=0 --group=0 --numeric-owner \
  -czf "$repo_dir/omp-termux.files.tar.gz" omp-*)
cp -f "$repo_dir/omp-termux.files.tar.gz" "$repo_dir/omp-termux.files"
touch "$out_dir/.nojekyll"
log "pacman repo ready: $repo_dir (${#pool_pkgs[@]} package(s))"
