#!/usr/bin/env bash
set -euo pipefail
# verify-artifact.sh <binary> — gate a built omp binary on the Termux
# contract: aarch64 ELF, bionic interpreter, zero glibc DT_NEEDED.
# A glibc-linked artifact must never reach packaging (it cannot start on
# Termux at all, and the failure looks like a missing file).
source "$(dirname "$0")/lib/common.sh"

bin="${1:-}"
[[ -n "$bin" && -f "$bin" ]] || die "usage: $0 <binary>"

# Prefer llvm-readelf/readelf; fall back to `file` heuristics.
readelf_bin=""
for c in llvm-readelf readelf aarch64-linux-gnu-readelf; do
  command -v "$c" >/dev/null 2>&1 && { readelf_bin="$c"; break; }
done

if [[ -n "$readelf_bin" ]]; then
  header="$("$readelf_bin" -h "$bin")"
  grep -q "Machine:.*AArch64" <<<"$header" || die "not an aarch64 ELF: $bin"
  interp="$("$readelf_bin" -l "$bin" | sed -n 's/.*Requesting program interpreter: \([^]]*\)].*/\1/p' | head -1)"
  [[ "$interp" == "/system/bin/linker64" ]] || \
    die "unexpected ELF interpreter '$interp' (want /system/bin/linker64 bionic): $bin"
  needed="$("$readelf_bin" -d "$bin" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')"
  log "DT_NEEDED: $(tr '\n' ' ' <<<"$needed")"
  if grep -Eq 'libc\.so\.6|libstdc\+\+\.so\.6|libgcc_s\.so\.1|ld-linux' <<<"$needed"; then
    die "glibc dependency found — this binary cannot run on Termux: $bin"
  fi
else
  warn "no readelf available; falling back to file(1) checks"
  require_cmd file
  desc="$(file "$bin")"
  log "$desc"
  grep -qi "aarch64\|ARM aarch64" <<<"$desc" || die "not an aarch64 ELF: $bin"
  grep -q "interpreter /system/bin/linker64" <<<"$desc" || \
    die "bionic interpreter not found in file description: $bin"
fi

log "artifact OK: $bin ($(du -h "$bin" | cut -f1), sha256 $(sha256_of "$bin"))"
