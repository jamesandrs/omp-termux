# pins.sh — GENERATED RECORD / offline fallback for omp-termux build inputs.
# Do NOT hand-bump the upstream version/commit: builds and the daily
# check resolve the latest upstream release purely at run time
# (scripts/resolve-upstream.sh); the workflow commits the resolved
# values back here as a record. patches/ are anchored to OMP_COMMIT and
# scripts/apply-patches.sh hard-fails when an anchor drifts.

# oh-my-pi upstream can1357/oh-my-pi. The daily scheduled workflow bumps
# OMP_VERSION/OMP_COMMIT automatically when upstream publishes a release.
OMP_VERSION="${OMP_VERSION:-19.8.14}"
OMP_REPO="${OMP_REPO:-https://github.com/can1357/oh-my-pi.git}"
OMP_COMMIT="${OMP_COMMIT:-b5d5c0788df0edc83b960a1765eae2158de9b53e}"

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
PKGREL="${PKGREL:-1}"
MAINTAINER="${MAINTAINER:-jamesandrs}"
TERMUX_PREFIX="/data/data/com.termux/files/usr"
