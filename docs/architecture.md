# Architecture

omp-termux is a patch + build overlay on [oh-my-pi](https://github.com/can1357/oh-my-pi), in the shape of
[opencode-termux](https://github.com/Hope2333/opencode-termux)'s native bionic line: one target (Android arm64), native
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
scripts/package.sh     .deb + .pkg.tar.xz (aarch64, $PREFIX/bin/omp) + SHA256SUMS
```

Key choices:

- **Same Bun version host/Android.** `Bun.build` emits bytecode; the
  embedded runtime must match. `scripts/lib/pins.sh` pins one version for
  both. (opencode-termux pins Android Bun 1.4.0 because 1.4.2 segfaulted on
  bionic; oh-my-pi needs >= 1.4.4, pinned 1.4.4 is device-validated as of 2026-12-18.)
- **Addon filed under `linux-arm64`.** Renaming the platform tag upstream
  would touch the loader, embed step, leaf-package naming, and update
  machinery. Patch 0001 makes the embedded manifest's `platformTag`
  authoritative in the loader (bundle-time `process.platform`/`arch`
  defines can reflect the build host — observed `linux-x64` on an
  aarch64 phone), and patch 0010 passes `target:
  bun-linux-arm64-android` alongside `executablePath` so those defines
  bake correctly in the first place.
- **Cross-compile in CI, not on device.** opencode-termux builds on-device
  because its TUI library needs grafting; omp's pieces cross-compile
  cleanly in principle (Rust + NDK, Bun template swap), so CI is the
  builder and the phone is the test target.
- **No self-update.** Upstream `omp update` resolves `android-arm64` as
  unsupported and stops; that is the safe behavior. Updates ship as
  omp-termux releases via `apt upgrade omp` / `pacman -Syu omp`, never
  as a glibc binary swap.

## Distribution: apt + pacman repos + auto-release

- **Flat repos as release assets, both package managers.** The
  packages (~120 MB each) exceed GitHub's 100 MB git file limit, so
  gh-pages branch hosting is impossible, and Pages' soft 100 GB/month
  bandwidth limit makes it the wrong host for package files anyway.
  GitHub Pages hosts only the installer (landing page + install.sh,
  deployed by `pages.yml`); the repository stays on Releases.
  `scripts/make-repos.sh` generates index files into `dist/` — a
  flat APT repo (`Packages{,.gz}`, `Release`; stanza `Filename` is the
  bare `.deb` basename) and the termux-pacman sync db
  (`omp-termux.db{,.tar.gz}`, `omp-termux.files{,.tar.gz}`; desc
  `%FILENAME%` is the bare package basename) — and they ship as GitHub
  Release assets next to the packages. Clients point at
  `https://github.com/jamesandrs/omp-termux/releases/latest/download`
  (apt: `deb [trusted=yes arch=aarch64] <base>/ ./`; pacman:
  `Server = <base>`), which always serves the newest release's
  indices and packages together, so upgrades just work.
  Package-manager formats only — no plain archive duplicating them.
- **Archive validation gates.** `.deb` archives pass
  `dpkg-deb --info`/`--contents`; pacman packages are built manually
  (`scripts/build-pacman-pkg.sh`, payload at the termux-pacman absolute
  path `data/data/com.termux/files/usr/bin/omp`, `.PKGINFO` `size` =
  exact payload bytes) and pass `xz -t` + member/size checks. A broken
  archive (the invalid-archive / disk-limit failure class) fails the
  build instead of shipping.
- **Unsigned repos.** apt uses `trusted=yes`, pacman
  `SigLevel = Optional TrustAll`; no GPG key to manage on-device,
  integrity from HTTPS plus per-package hashes in the indices.
- **Installer** (`install.sh`) auto-detects termux-pacman vs apt/pkg,
  registers the matching repo, and installs; `--direct` keeps the
  SHA-256-verified direct-download fallback.
- **Daily auto-release**: the scheduled workflow runs at 00:00 UTC
  `scripts/check-upstream.sh` against [`can1357/oh-my-pi`](https://github.com/can1357/oh-my-pi) releases.
  Newer upstream → resolve latest (no manual pin), build, publish GitHub
  release `v<ver>-termux.1`, update both repos, commit the resolved record.
  Unchanged → exit before building. Patch drift → failed run, no
  release, no issue opened (log in the run summary/artifact). Manual dispatch builds an artifact only; release tags build,
  publish, and update both repos. Commits never trigger builds.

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
