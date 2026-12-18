# omp-termux

[oh-my-pi](https://github.com/can1357/oh-my-pi) (`omp`) for **Termux on Android arm64** —
a native bionic build with zero glibc dependencies, modeled on
[opencode-termux](https://github.com/Hope2333/opencode-termux).

Upstream `omp` ships `linux-arm64` binaries linked against glibc. Termux runs on
Android's bionic libc, has no `/bin`, `/usr`, or glibc loader, so the official
binary cannot start there. This repo is a patch + build overlay: it fetches a
pinned oh-my-pi tree, applies a small Termux patch series, cross-compiles the
Rust native addon for `aarch64-linux-android`, and compiles the CLI with the
official Android (bionic) Bun as the embedded runtime.

## Status

Early. The build pipeline, patch series, packaging, and CI are in place; the
first end-to-end device validation is still pending. Expect breakage, and
please file issues with `tools/probe-device.sh` output attached.

Target environment:

- Android arm64 (aarch64), Android API >= 28 (Android 9+)
- Termux (F-Droid / GitHub builds), `$PREFIX=/data/data/com.termux/files/usr`
- Reference device kernel: `Linux localhost 6.6.58-android15-8-... aarch64 Android`

## Install

Once a release is published:

```bash
curl -fsSL https://raw.githubusercontent.com/jamesandrs/omp-termux/main/install.sh | sh
omp --version
```

The installer refuses to run outside Termux/aarch64, downloads the release
tarball, verifies its SHA-256, and installs `omp` into `$PREFIX/bin`.

Recommended Termux packages for full functionality:

```bash
pkg install git ripgrep fd termux-api
```

(`termux-api` + the Termux:API app enable clipboard integration; upstream omp
already speaks `termux-clipboard-get/set`.)

## How it works

| Piece | Upstream | omp-termux |
|---|---|---|
| JS runtime | glibc Bun (`bun-linux-arm64`) | official Android Bun (`bun-linux-aarch64-android`, bionic) used as the `Bun.build` compile template via `executablePath` |
| Rust natives (`pi_natives.*.node`) | `aarch64-unknown-linux-gnu` | `aarch64-linux-android` via NDK clang, embedded under the `linux-arm64` tag the loader expects |
| Platform detection | `process.platform === "linux"` | patch series maps Android Bun's `"android"` onto the linux paths where bionic behaves like Linux |
| Shell paths | `/bin/sh`, `/bin`, `/usr/bin` | `$PREFIX/bin` first (Termux has no `/bin`) |
| Self-update | downloads glibc `linux-arm64` build | left unsupported on `android-arm64` on purpose — update via omp-termux releases / `pkg` instead of bricking the install with a glibc binary |
| Embeddings (`fastembed`/`onnxruntime-node`) | on-demand glibc install | not supported on Termux yet; the feature must degrade, not crash (tracked in `docs/porting-notes.md`) |

Build focus is Termux only: one target (`android-arm64`), one package name
(`omp`), no glibc/musl/proot variants.

## Build

CI (`.github/workflows/build.yml`) is the reference builder: it cross-compiles
on `ubuntu-latest` with the Android NDK and uploads a `.deb`, a tarball, and
checksums. On a tag (`v<omp-version>-termux.<n>`) it publishes a GitHub release.

Locally (Linux x86_64 host with Bun, Rust nightly from upstream's
`rust-toolchain.toml`, and an Android NDK):

```bash
export ANDROID_NDK_HOME=$HOME/Android/Sdk/ndk/<version>
make build        # fetch + patch + natives + compile + verify
make package      # .deb + tarball + SHA256SUMS under dist/
make test         # shell unit tests (no upstream tree needed)
```

Pins live in `scripts/lib/pins.sh` (oh-my-pi commit/version, Bun version,
Android API level). Bump them deliberately; the patch series is anchored to the
pinned tree and `scripts/apply-patches.sh` fails loud when an anchor drifts —
never silent-skip a patch and ship a broken binary.

## Layout

```text
patches/     Termux patch series applied to the pinned oh-my-pi tree
scripts/     fetch, patch, build natives, compile, verify, package
tools/       device probe for bug reports
docs/        architecture + porting notes (blocker matrix)
tests/       shell unit tests
.github/     CI build + upstream drift probe
```

## Credits / license

oh-my-pi is MIT-licensed by Stencil Labs, Inc.; this overlay is MIT too.
Build approach follows opencode-termux's native bionic line.
