#!/usr/bin/env bash
set -euo pipefail
# build-natives.sh — cross-compile crates/natives (pi_natives) for
# aarch64-linux-android (bionic) and stage it where upstream's embed step
# expects the linux-arm64 addon:
#   $SRC_DIR/packages/natives/native/pi_natives.linux-arm64.node
# The filename keeps the linux-arm64 tag on purpose: patch 0001 maps
# Android's process.platform onto that tag in the loader.
source "$(dirname "$0")/lib/common.sh"

require_cmd cargo
[[ -d "$SRC_DIR/crates/natives" ]] || die "upstream tree missing: $SRC_DIR (run scripts/fetch-upstream.sh)"

NDK_HOME="${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}"
[[ -n "$NDK_HOME" && -d "$NDK_HOME" ]] || die "set ANDROID_NDK_HOME to an Android NDK ($NDK_VERSION) install"
TOOLCHAIN="$NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64"
[[ -d "$TOOLCHAIN" ]] || die "NDK linux-x86_64 toolchain not found under $NDK_HOME"
CLANG="$TOOLCHAIN/bin/aarch64-linux-android${ANDROID_API}-clang"
[[ -x "$CLANG" ]] || die "NDK clang not found: $CLANG"

# Rust target std for android (toolchain itself comes from upstream's
# rust-toolchain.toml nightly pin, honored by rustup inside $SRC_DIR).
if command -v rustup >/dev/null 2>&1; then
  (cd "$SRC_DIR" && rustup target add "$RUST_TARGET")
fi

# cc-rs (tree-sitter grammars, pcre2, onig, opus, zstd...) and the linker
# both go through the NDK clang for the target API level.
export CC_aarch64_linux_android="$CLANG"
export CXX_aarch64_linux_android="${CLANG}++"
export AR_aarch64_linux_android="$TOOLCHAIN/bin/llvm-ar"
export RANLIB_aarch64_linux_android="$TOOLCHAIN/bin/llvm-ranlib"
export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$CLANG"
# Bionic has no libgcc; keep C deps from probing host paths.
export CFLAGS_aarch64_linux_android="-DANDROID -fPIC"
export TARGET_CC="$CLANG" TARGET_AR="$AR_aarch64_linux_android"

log "building omp-natives for $RUST_TARGET (API $ANDROID_API, profile ci)"
# --profile ci: upstream's thin-LTO release profile; fat LTO (release) is
# needlessly slow for a single-target Termux build.
(cd "$SRC_DIR" && cargo build --profile ci -p omp-natives --target "$RUST_TARGET" --locked)

built="$SRC_DIR/target/$RUST_TARGET/ci/libpi_natives.so"
[[ -f "$built" ]] || die "expected cdylib not found: $built"

dest="$SRC_DIR/packages/natives/native/pi_natives.linux-arm64.node"
cp "$built" "$dest"

# The loader rejects addons without the release version stamp; upstream's
# stamp script writes it into a reserved slot in the binary.
require_cmd bun
(cd "$SRC_DIR" && bun scripts/stamp-native-version.ts "$dest")

log "native addon staged: $dest ($(du -h "$dest" | cut -f1))"
