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

log "cloning $OMP_REPO @ $OMP_COMMIT"
git clone --filter=blob:none --sparse --no-checkout "$OMP_REPO" "$SRC_DIR"
git -C "$SRC_DIR" sparse-checkout set packages crates scripts patches docs
git -C "$SRC_DIR" checkout --quiet "$OMP_COMMIT"

actual="$(git -C "$SRC_DIR" rev-parse HEAD)"
[[ "$actual" == "$OMP_COMMIT" ]] || die "checkout mismatch: got $actual want $OMP_COMMIT"
log "upstream ready: oh-my-pi $OMP_VERSION ($OMP_COMMIT)"
