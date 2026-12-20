# pins.sh — single source of truth for omp-termux build inputs.
# Bump deliberately: patches/ are anchored to OMP_COMMIT and
# scripts/apply-patches.sh hard-fails when an anchor drifts.

# oh-my-pi upstream can1357/oh-my-pi. The daily scheduled workflow bumps
# OMP_VERSION/OMP_COMMIT automatically when upstream publishes a release.
OMP_VERSION="${OMP_VERSION:-19.8.6}"
OMP_REPO="${OMP_REPO:-https://github.com/can1357/oh-my-pi.git}"
OMP_COMMIT="${OMP_COMMIT:-d2bc257862d32a378efb5d776714949235aa3153}"

# Bun: host compiler and Android runtime template MUST be the same version —
# Bun.build emits bytecode for the host version and embeds it into the
# Android binary. oh-my-pi requires bun >= 1.4.4 (packageManager/engines).
# NOTE(opencode-termux #23): bun 1.4.2 segfaulted on bionic during TUI
# startup; if 1.4.4 regresses on device, pin down here and document why.
BUN_VERSION="${BUN_VERSION:-1.4.4}"

# Android target: arm64 only, API 28+ (Android 9), matching opencode-termux.
ANDROID_API="${ANDROID_API:-28}"
RUST_TARGET="aarch64-linux-android"
# NDK release used by CI (nttld/setup-ndk). Local builds use $ANDROID_NDK_HOME.
# r30 is the current NDK LTS (30.0.16248370); r31 is still beta.
NDK_VERSION="${NDK_VERSION:-r30}"

# Release/package identity.
PKG_NAME="omp"
PKGREL="${PKGREL:-2}"
MAINTAINER="${MAINTAINER:-jamesandrs}"
TERMUX_PREFIX="/data/data/com.termux/files/usr"
