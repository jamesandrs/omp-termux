#!/usr/bin/env bash
set -euo pipefail
# build.sh — full Termux build: fetch -> patch -> install JS deps ->
# build Rust natives (bionic) -> compile with Android Bun -> verify ELF.
# Output: $ARTIFACT_DIR/omp (+ build.json provenance).
# Auto-detect latest upstream release unless explicitly pinned:
# OMP_PINNED=1 or OMP_VERSION in env keeps pins.sh values.
_explicit_version="${OMP_VERSION:-}"
_explicit_artifact_dir="${ARTIFACT_DIR:-}"
source "$(dirname "$0")/lib/common.sh"
if [[ "${OMP_PINNED:-0}" != "1" && -z "$_explicit_version" ]]; then
  eval "$("$ROOT_DIR/scripts/resolve-upstream.sh")"
  export OMP_VERSION OMP_COMMIT
  ARTIFACT_DIR="${_explicit_artifact_dir:-$BUILD_DIR/artifacts/$OMP_VERSION}"
  log "auto-detected latest upstream: omp $OMP_VERSION ($OMP_COMMIT)"
fi

require_cmd bun
# Files pushed via the GitHub contents API land non-executable; fix modes.
chmod +x "$ROOT_DIR"/scripts/*.sh "$ROOT_DIR"/tests/run.sh "$ROOT_DIR"/tools/*.sh 2>/dev/null || true
require_cmd git
host_bun="$(bun --version)"
[[ "$host_bun" == "$BUN_VERSION" ]] || \
  warn "host bun is $host_bun, pin is $BUN_VERSION — bytecode/runtime mismatch risk"

"$ROOT_DIR/scripts/fetch-upstream.sh"
"$ROOT_DIR/scripts/apply-patches.sh"

# JS dependencies for the bundle. --ignore-scripts: native install scripts
# would fetch/build glibc addons we replace with the bionic build anyway.
# But root `prepare` must still run explicitly: it generates gitignored
# viewer.generated.json / extension.generated.json that the bundle
# statically imports (missing them fails compile-binary resolution).
log "installing JS dependencies (bun install --ignore-scripts)"
(cd "$SRC_DIR" && bun install --ignore-scripts --frozen-lockfile)
log "generating bundle assets (bun run prepare)"
(cd "$SRC_DIR" && bun run prepare)
[[ -f "$SRC_DIR/packages/coding-agent/src/export/html/viewer.generated.json" ]] \
  || die "prepare did not generate viewer.generated.json"
[[ -f "$SRC_DIR/packages/coding-agent/src/tools/browser/relay/extension.generated.json" ]] \
  || die "prepare did not generate extension.generated.json"

"$ROOT_DIR/scripts/build-natives.sh"

android_bun="$("$ROOT_DIR/scripts/fetch-android-bun.sh" | tail -1)"
[[ -x "$android_bun" ]] || die "android bun not executable: $android_bun"

mkdir -p "$ARTIFACT_DIR"
outfile="$ARTIFACT_DIR/omp"
log "compiling omp $OMP_VERSION for android-arm64 (Termux)"
OMP_SRC="$SRC_DIR" ANDROID_BUN="$android_bun" OMP_OUTFILE="$outfile" \
  bun "$ROOT_DIR/scripts/compile-binary.ts"
chmod +x "$outfile"

"$ROOT_DIR/scripts/verify-artifact.sh" "$outfile"

cat >"$ARTIFACT_DIR/build.json" <<EOF
{
  "name": "omp-termux",
  "omp_version": "$OMP_VERSION",
  "omp_commit": "$OMP_COMMIT",
  "omp_repo": "$OMP_REPO",
  "bun_version": "$BUN_VERSION",
  "target": "android-arm64",
  "android_api": $ANDROID_API,
  "sha256": "$(sha256_of "$outfile")",
  "size_bytes": $(stat -c%s "$outfile" 2>/dev/null || stat -f%z "$outfile")
}
EOF
log "build complete: $outfile"
log "provenance:     $ARTIFACT_DIR/build.json"
