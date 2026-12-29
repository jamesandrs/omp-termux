# omp-termux

[![Build](https://github.com/jamesandrs/omp-termux/actions/workflows/build.yml/badge.svg)](https://github.com/jamesandrs/omp-termux/actions/workflows/build.yml)
[![Latest release](https://img.shields.io/github/v/release/jamesandrs/omp-termux)](https://github.com/jamesandrs/omp-termux/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[oh-my-pi](https://github.com/can1357/oh-my-pi) (`omp`) for **Termux on
Android arm64** — a native bionic build with zero glibc dependencies,
modeled on [opencode-termux](https://github.com/Hope2333/opencode-termux)'s
native line.

Upstream `omp` ships `linux-arm64` binaries linked against glibc. Termux
runs on Android's bionic libc, has no `/bin`, `/usr`, or glibc loader, so
the official binary cannot start there. This repo is a patch + build
overlay: it fetches a pinned oh-my-pi tree from upstream
[`can1357/oh-my-pi`](https://github.com/can1357/oh-my-pi), applies a small Termux patch series, cross-compiles
the Rust native addon for `aarch64-linux-android`, and compiles the CLI
with the official Android (bionic) [Bun](https://github.com/oven-sh/bun) as the embedded runtime.

## Status

**Working and device-validated** on Termux (2026-12-18, oh-my-pi 19.8.2,
reference kernel `Linux localhost 6.6.58-android15-8-g33c1ba9ffede-4k
aarch64 Android`): TUI starts and runs on-device.

Requirements:

- Android arm64 (aarch64), Android API >= 28 (Android 9+)
- Termux (F-Droid / GitHub builds), `$PREFIX=/data/data/com.termux/files/usr`

Known limitations (honest list, see `docs/porting-notes.md`):

- Embeddings / tiny models / STT (`fastembed`, `onnxruntime-node`,
  sherpa-onnx) fetch glibc bindings upstream — **not supported** on Termux.
- Desktop automation (X11/Wayland/AT-SPI) is unavailable on Android.
- Voice/WebRTC audio, native PDF page rasterization (falls back to
  pdftoppm → mutool → Camoufox render), and ~39 minor on-demand AST
  grammars are gated off on Android to keep the binary smaller
  (patch 0013); the 17 linked grammars and PDF-to-Markdown work.
  Measured v19.8.6-termux.3 packages: `.deb` 112,073,460 bytes and
  `.pkg.tar.xz` 112,048,944 bytes (~112 MB each, vs ~123 MB / ~116 MB
  on termux.2 — about 11 MB smaller deb). Patch 0013 stubs are not
  device-verified yet.
- Android startup caps (patch 0015, not device-verified yet):
  model-discovery budgets capped at 4s, loopback discovery probes
  500ms, session-lease wait 500ms, natives cleanup/mesh bind deferred
  off first paint, Camoufox memory caps, puppeteer-core stubbed out
  of the bundle. Bytecode stays on.
- Native clipboard is gated off; clipboard works via Termux:API
  (`termux-clipboard-get/set`, needs the Termux:API app + `apt install termux-api`).
- Browser tool: [Camoufox](https://bd-loser.github.io/opencode-bionic)
  is the only supported browser (no fallback browser). The installer
  `--browser` flag installs it from the bd-loser opencode-bionic apt
  repository (package `camoufox`, ~72 MiB download, ~294 MiB
  installed; binary `$PREFIX/opt/camoufox/camoufox-bin`, wrapper
  `$PREFIX/bin/camoufox`) — see
  [Installation script with browser tool](#installation-script-with-browser-tool).
  Apt modes only: `--pacman --browser` fails before installing
  anything. A Camoufox device spike passed 2026-12-29, but the full
  omp browser backend on Camoufox is not device-verified yet.
  Known losses vs a desktop browser backend: PDF print, recording,
  WebMCP, metrics, and relay are unavailable.
- Self-update is intentionally unsupported — update via apt/pacman (below),
  never via a glibc binary swap.

## Install

### Installation script (recommended)

One command — auto-detects apt vs termux-pacman, registers the
omp-termux repository (flat apt/pacman repo served from GitHub
Releases, both formats; installer hosted on
[GitHub Pages](https://jamesandrs.github.io/omp-termux))
and installs `omp`:

```bash
curl -fsSL https://jamesandrs.github.io/omp-termux/install.sh | sh
omp --version
```

The installer also automatically installs the recommended Termux
packages for full functionality — `git`, `ripgrep`, `fd`, `termux-api`.
To install them yourself instead:

```bash
apt install git ripgrep fd termux-api
```

### Installation script with browser tool

Same installer, plus Camoufox from the bd-loser opencode-bionic apt
repository (~72 MiB download, ~294 MiB installed) for omp's browser
tool. Apt modes only (`--apt`, auto resolving to apt, or `--direct`
on an apt device); with termux-pacman the installer fails before
installing anything. The repository key is downloaded directly,
verified against its pinned fingerprint, and registered with
`signed-by` — no repo-setup script is piped to a shell:

```bash
curl -fsSL https://jamesandrs.github.io/omp-termux/install.sh | sh -s -- --browser
```

### Manual install — apt (.deb)

Download `omp_<version>_aarch64.deb` from the
[latest release](https://github.com/jamesandrs/omp-termux/releases/latest),
then:

```bash
apt install ./omp_<version>_aarch64.deb
```

### Manual install — termux-pacman

Download `omp-<version>-1-aarch64.pkg.tar.xz` from the
[latest release](https://github.com/jamesandrs/omp-termux/releases/latest),
then:

```bash
pacman -U ./omp-<version>-1-aarch64.pkg.tar.xz
```

Verify manual downloads against the release `SHA256SUMS`.

### Direct download (no repository registered)

The installer downloads the package file from the release, verifies
its SHA-256, and installs it directly — no apt/pacman repository is
registered, so upgrades are manual:

```bash
curl -fsSL https://jamesandrs.github.io/omp-termux/install.sh | sh -s -- --direct
```

### Upgrade — apt

```bash
apt upgrade omp
```

### Upgrade — termux-pacman

```bash
pacman -Syu omp
```

### What the installer registers

The installer refuses to run outside Termux/aarch64. For apt it
writes exactly one source file,
`$PREFIX/etc/apt/sources.list.d/omp-termux.list`:

```text
deb [trusted=yes arch=aarch64] https://github.com/jamesandrs/omp-termux/releases/latest/download/ ./
```

For termux-pacman it appends one repo section to
`$PREFIX/etc/pacman.conf`:

```ini
[omp-termux]
SigLevel = Optional TrustAll
Server = https://github.com/jamesandrs/omp-termux/releases/latest/download
```

(Both repos are unsigned — `trusted=yes` / `TrustAll`; integrity comes
from HTTPS plus the per-package hashes in the repo indices, which the
package manager verifies. Force a mode with `--apt` / `--pacman`.)

With `--browser` it additionally registers the Camoufox apt
repository: the signing key at
`$PREFIX/etc/apt/keyrings/opencode-bionic.gpg` (fingerprint
`668F96651895B29277ADB5FC9439E5CB6EDA8600`, verified before anything
is registered) and one source file,
`$PREFIX/etc/apt/sources.list.d/opencode-bionic.list`:

```text
deb [arch=aarch64 signed-by=/data/data/com.termux/files/usr/etc/apt/keyrings/opencode-bionic.gpg] https://bd-loser.github.io/opencode-bionic stable main
```

## How it works

| Piece | Upstream | omp-termux |
|---|---|---|
| JS runtime | glibc Bun (`bun-linux-arm64`) | official Android Bun (`bun-linux-aarch64-android`, bionic) as the `Bun.build` compile template via `executablePath`, with `target: bun-linux-arm64-android` so platform/arch defines bake correctly |
| Rust natives (`pi_natives.*.node`) | `aarch64-unknown-linux-gnu` | `aarch64-linux-android` via NDK clang, embedded under the `linux-arm64` tag; the loader treats the embedded manifest tag as authoritative |
| Platform detection | `process.platform === "linux"` | patch series maps Android onto the linux paths where bionic behaves like Linux |
| Shell paths | `/bin/sh`, `/bin`, `/usr/bin` | `$PREFIX/bin` first (Termux has no `/bin`) |
| Clipboard | `arboard` (desktop) | gated off on Android; JS layer uses `termux-clipboard-*` |
| Self-update | downloads glibc `linux-arm64` build | unsupported on purpose — update via `apt upgrade omp` / `pacman -Syu omp` |
| Embeddings (`fastembed`/`onnxruntime-node`) | on-demand glibc install | not supported on Termux |

Build focus is Termux only: one target (`android-arm64`), one package
name (`omp`), no glibc/musl/proot variants. Package-manager formats
only (`.deb` + `.pkg.tar.xz`) — no plain archive duplicating them.

## Releases & updates

- A **daily scheduled workflow** (00:00 UTC) checks [`can1357/oh-my-pi`](https://github.com/can1357/oh-my-pi)
  for a newer
  release. If one exists, it resolves the latest upstream version (no manual pin), builds, publishes a GitHub
  release (`v<version>-termux.1`, with `.deb`, `.pkg.tar.xz`,
  `SHA256SUMS`, plus the apt/pacman repo indices as release assets),
  and commits the resolved version record to `scripts/lib/pins.sh`. If
  upstream is unchanged, it exits without building. If the patch series
  no longer applies, the run fails and publishes nothing (log tail in
  the run summary, full `build.log` as an artifact; no issue is opened).
- Manual builds: Actions → **Build omp-termux** → Run workflow
  (artifact only). Commits never trigger builds.
- Release tags `v<version>-termux.<n>` build + publish (indices included
  as release assets; `releases/latest/download` always serves the
  newest release's indices and packages together, so upgrades
  just work).

## Build from source

CI (`.github/workflows/build.yml`) is the reference builder. Locally
(Linux x86_64 host): Bun at exactly the `BUN_VERSION` pin in
`scripts/lib/pins.sh` (host and Android Bun must match), Rust via
rustup (channel from upstream's `rust-toolchain.toml`), Android NDK
at the `NDK_VERSION` pin (r30 LTS), plus `dpkg-deb`/`xz` for
packaging. Full guide: `CONTRIBUTING.md`.

```bash
make test         # shell unit tests (no upstream tree needed)
export ANDROID_NDK_HOME=/path/to/android-ndk-r30
make build        # fetch + patch + natives + compile + verify
make package      # .deb + pacman pkg + SHA256SUMS under dist/
```

`scripts/lib/pins.sh` is the generated record / offline fallback (never hand-bump the upstream version — builds resolve latest at run time via `scripts/resolve-upstream.sh`) (oh-my-pi commit/version, Bun version,
Android API level). The patch series is anchored to the resolved upstream tree and
`scripts/apply-patches.sh` fails loud when an anchor drifts — never
silent-skip a patch and ship a broken binary. See `CONTRIBUTING.md`.

## Layout

```text
patches/     Termux patch series applied to the pinned oh-my-pi tree
scripts/     fetch, patch, build natives, compile, verify, package,
             apt+pacman repo generation, upstream release check
tools/       device probe for bug reports
docs/        architecture + porting notes (blocker matrix)
tests/       shell unit tests
.github/     CI build / auto-release + issue & PR templates
install.sh   one-command installer (auto-detects apt/pacman, direct fallback)
```

## Credits / license

[oh-my-pi](https://github.com/can1357/oh-my-pi) is MIT-licensed by Stencil Labs, Inc.; this overlay is MIT too
(see `LICENSE`). Build approach follows [opencode-termux](https://github.com/Hope2333/opencode-termux)'s native bionic
line. Not affiliated with the [oh-my-pi](https://github.com/can1357/oh-my-pi) or Termux projects.
