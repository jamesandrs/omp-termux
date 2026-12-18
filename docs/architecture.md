# Architecture

omp-termux is a patch + build overlay on oh-my-pi, in the shape of
opencode-termux's native bionic line: one target (Android arm64), native
bionic runtime, zero glibc, fail-loud patching, Termux packaging.

## Why upstream omp cannot run on Termux

1. **Runtime**: release binaries embed glibc Bun (`bun-linux-arm64`).
   Termux/Android has bionic libc and `/system/bin/linker64`; a glibc ELF
   fails to exec (`No such file or directory` for the missing loader).
2. **Native addon**: `pi_natives.linux-arm64.node` is built for
   `aarch64-unknown-linux-gnu`; dlopen under bionic fails on glibc symbols.
3. **Platform identity**: Android Bun reports `process.platform === "android"`.
   Upstream's natives loader derives `android-arm64`, which is not in its
   supported set, and several `platform === "linux"` branches (XDG, vault,
   subreaper) would be skipped.
4. **Filesystem layout**: no `/bin`, `/usr/bin`, or `/tmp` contract; shells
   and tools live under `$PREFIX=/data/data/com.termux/files/usr`, temp
   under `$PREFIX/tmp` (`$TMPDIR`).

## Build pipeline (CI reference builder)

```text
scripts/build.sh
  fetch-upstream.sh    sparse clone of pinned oh-my-pi commit
  apply-patches.sh     patches/*.patch, fail loud on anchor drift
  bun install          host Bun, --ignore-scripts (no glibc addons)
  build-natives.sh     cargo -p omp-natives --target aarch64-linux-android
                       (NDK clang, API 28) -> pi_natives.linux-arm64.node
                       + upstream version stamp
  fetch-android-bun.sh official bun-linux-aarch64-android (pinned version)
  compile-binary.ts    upstream compileCodingAgent() with
                       executablePath = Android Bun,
                       native = linux-arm64 (the staged bionic addon)
  verify-artifact.sh   aarch64 + /system/bin/linker64 + no glibc DT_NEEDED
scripts/package.sh     .deb (aarch64, $PREFIX/bin/omp) + tarball + SHA256SUMS
```

Key choices:

- **Same Bun version host/Android.** `Bun.build` emits bytecode; the
  embedded runtime must match. `scripts/lib/pins.sh` pins one version for
  both. (opencode-termux pins Android Bun 1.4.0 because 1.4.2 segfaulted on
  bionic; oh-my-pi needs >= 1.4.4, so device validation of the pinned
  version is a release gate — see porting-notes.)
- **Addon filed under `linux-arm64`.** Renaming the platform tag upstream
  would touch the loader, embed step, leaf-package naming, and update
  machinery. Mapping `"android" -> "linux"` in the loader (patch 0001) is
  one anchored hunk and keeps every other contract intact.
- **Cross-compile in CI, not on device.** opencode-termux builds on-device
  because its TUI library needs grafting; omp's pieces cross-compile
  cleanly in principle (Rust + NDK, Bun template swap), so CI is the
  builder and the phone is the test target.
- **No self-update.** Upstream `omp update` resolves `android-arm64` as
  unsupported and stops; that is the safe behavior. Updates ship as
  omp-termux releases (tarball/`pkg`), never as a glibc binary swap.

## Runtime contract

- Binary: single ELF at `$PREFIX/bin/omp`, interpreter
  `/system/bin/linker64`, DT_NEEDED limited to bionic system libs.
- Native addon: embedded zstd frame, extracted by the upstream loader to
  `~/.omp/natives/<version>/` on first run (same as desktop).
- Config/state: `~/.omp`, XDG dirs under `$HOME` — unchanged from upstream.
- Clipboard: upstream already prefers `termux-clipboard-get/set` when
  `TERMUX_VERSION` is set (needs Termux:API).
- Shell tool: embedded bash engine (Rust) for commands; external shell
  discovery finds `$PREFIX/bin/bash` via PATH / patch 0002.
