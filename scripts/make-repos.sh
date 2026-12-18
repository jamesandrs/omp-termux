#!/usr/bin/env bash
set -euo pipefail
# make-repos.sh <dist-dir> <output-dir>
#
# Generate BOTH package repositories into one static site tree (GitHub
# Pages): the APT repo at the root (dists/ + pool/) and the
# termux-pacman repo under pacman/aarch64/. One site, two package
# managers; packages accumulate across runs in both.
source "$(dirname "$0")/lib/common.sh"

dist_dir="${1:-}"
out_dir="${2:-}"
[[ -n "$dist_dir" && -n "$out_dir" ]] || die "usage: make-repos.sh <dist-dir> <output-dir>"

"$ROOT_DIR/scripts/make-apt-repo.sh" "$dist_dir" "$out_dir"
"$ROOT_DIR/scripts/make-pacman-repo.sh" "$dist_dir" "$out_dir"
log "repos ready: $out_dir (apt + pacman)"
