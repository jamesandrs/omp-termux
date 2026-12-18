#!/usr/bin/env bash
set -euo pipefail
# apply-patches.sh — apply patches/*.patch to $SRC_DIR, fail loud on drift.
# A patch that no longer applies means upstream moved an anchor: stop and
# rebase the series instead of shipping a silently unpatched binary
# (opencode-termux issue #42 class). Already-applied patches are detected
# via reverse-apply check, so re-running is safe.
source "$(dirname "$0")/lib/common.sh"

require_cmd git
[[ -d "$SRC_DIR/.git" ]] || die "upstream tree missing: $SRC_DIR (run scripts/fetch-upstream.sh)"

shopt -s nullglob
patches=("$ROOT_DIR"/patches/*.patch)
[[ ${#patches[@]} -gt 0 ]] || die "no patches found under $ROOT_DIR/patches"

for patch in "${patches[@]}"; do
  name="$(basename "$patch")"
  if git -C "$SRC_DIR" apply --reverse --check "$patch" 2>/dev/null; then
    log "patch already applied: $name"
  elif git -C "$SRC_DIR" apply --check "$patch" 2>/dev/null; then
    git -C "$SRC_DIR" apply "$patch"
    log "patch applied: $name"
  else
    die "patch does not apply (anchor drift?): $name — rebase the series against $OMP_COMMIT"
  fi
done
log "patch series OK (${#patches[@]} patches)"
