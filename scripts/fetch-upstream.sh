#!/usr/bin/env bash
set -euo pipefail
# fetch-upstream.sh — clone the pinned oh-my-pi tree into $SRC_DIR.
# Sparse + blob-filtered: the full repo carries site/assets/python trees the
# Termux build never touches. Idempotent; a tree at the wrong commit is reset.
source "$(dirname "$0")/lib/common.sh"

require_cmd git
mkdir -p "$BUILD_DIR"

if [[ -d "$SRC_DIR/.git" ]]; then
  current="$(git -C "$SRC_DIR" rev-parse HEAD 2>/dev/null || echo none)"
  if [[ "$current" == "$OMP_COMMIT" ]]; then
    log "upstream already at $OMP_COMMIT ($SRC_DIR)"
    exit 0
  fi
  warn "upstream at $current, want $OMP_COMMIT — refetching"
  rm -rf "$SRC_DIR"
fi

# CI cache restore recreates $SRC_DIR/target (cargo build cache) before
# this clone runs, and git clone refuses a non-empty destination. Park
# the cached target dir aside and restore it into the fresh clone.
parked_target=""
if [[ -d "$SRC_DIR" && ! -d "$SRC_DIR/.git" ]]; then
  extra="$(find "$SRC_DIR" -mindepth 1 -maxdepth 1 ! -name target -print -quit)"
  [[ -z "$extra" ]] || die "$SRC_DIR exists without .git and contains unexpected entry: $extra"
  if [[ -d "$SRC_DIR/target" ]]; then
    parked_target="$BUILD_DIR/.target-cache-parked"
    rm -rf "$parked_target"
    mv "$SRC_DIR/target" "$parked_target"
    log "parked cached cargo target dir aside for clone"
  fi
  rmdir "$SRC_DIR"
fi

log "cloning $OMP_REPO @ $OMP_COMMIT"
git clone --filter=blob:none --sparse --no-checkout "$OMP_REPO" "$SRC_DIR"
git -C "$SRC_DIR" sparse-checkout set packages crates scripts patches docs
git -C "$SRC_DIR" checkout --quiet "$OMP_COMMIT"

if [[ -n "$parked_target" ]]; then
  mv "$parked_target" "$SRC_DIR/target"
  log "restored cached cargo target dir"
fi

actual="$(git -C "$SRC_DIR" rev-parse HEAD)"
[[ "$actual" == "$OMP_COMMIT" ]] || die "checkout mismatch: got $actual want $OMP_COMMIT"
log "upstream ready: oh-my-pi $OMP_VERSION ($OMP_COMMIT)"
