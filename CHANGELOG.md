# Changelog

All notable omp-termux releases. Versions track upstream [oh-my-pi](https://github.com/can1357/oh-my-pi);
`-termux.<n>` is the packaging revision.

## Unreleased

- Patch 0015 Android startup caps + size: model-discovery budgets
  capped at 4s on Android (was 15s/10s awaited), loopback
  `openai-models-list` probes capped at 500ms, session-lease
  synchronous wait capped at 500ms (was 10s frozen TUI on a stale
  daemon socket), natives stale-cleanup and initial mesh bind
  deferred off first paint, Camoufox cache/session-history/process
  caps, and puppeteer-core + chromium-bidi stubbed out of the
  Termux bundle (unreachable since Camoufox-only 0014; est. 3–6 MB,
  unmeasured until CI). Bytecode kept — no startup tradeoff.
  Not device-verified yet.
- Fix patch 0013 anchor drift against oh-my-pi 19.8.14: upstream added
  `LiveSocketAudio` (host-socket Opus audio, `SocketAudioCore` /
  `SocketAudioCallbacks` / `SocketAudioOptions` in `omp-voice`), so the
  Android live stub now mirrors that surface too and `open` fails
  honestly. Only `live.rs` drifted; the other eight 0013 files apply
  unchanged. Re-verified locally against the 19.8.14 file texts
  (applies clean + reverse-check, stub signatures matched to upstream
  `crates/voice/src/live/socket.rs`); full `cargo check` and device
  verification still pending CI/device.
- Browser tool is Camoufox-only: installer `--browser` now installs
  Camoufox (package `camoufox` 159.0b35, ~72 MiB download, ~294 MiB
  installed vs ~670 MB) from the bd-loser opencode-bionic apt
  repository instead of x11 Chromium — there is no Chromium fallback
  and no `--browser=chromium`. The installer writes the apt source
  and key directly (no curl|bash repo-setup), pins the key via
  `signed-by=$PREFIX/etc/apt/keyrings/opencode-bionic.gpg`, and
  verifies the exact key fingerprint
  `668F96651895B29277ADB5FC9439E5CB6EDA8600` before registering
  anything. Apt modes only (`--apt`, auto resolving to apt,
  `--direct` on an apt device); pacman modes and invalid
  `OMP_TERMUX_BROWSER` values now fail before dispatch, before
  anything is installed. Camoufox device spike PASS 2026-12-29;
  full omp browser backend not device-verified yet (PDF print,
  recording, WebMCP, metrics, and relay unavailable).

## 19.8.8-termux.1 — 2026-12-22

- Fix patch 0013 anchor drift against oh-my-pi 19.8.8: upstream moved
  the microphone opener into `omp-voice` (`open_capture` /
  `CaptureOpened`), so the Android audio stub now mirrors that surface
  and fails honestly. Series re-verified locally (applies clean,
  `cargo check` Android target passes, 70 warnings = baseline);
  not device-verified on 19.8.8 yet.

## 19.8.6-termux.3 — 2026-12-20

- Size: drop dead Android dependencies (patch 0013) — `omp-voice`
  (no Android audio backend; audio/live/desktop system-audio now
  report unavailable honestly), `hayro` PDF rasterizer (JS fallback:
  pdftoppm → mutool → headless Chromium), `image/bmp`, and
  `omp-ast` wasm grammars (wasmtime/cranelift; ~39 minor on-demand
  languages unavailable on Termux, 17 linked grammars unaffected,
  no grammar downloads attempted). Android crate graph measured
  locally 673 → 540 names. JS bundle whitespace-minified (syntax
  minify stays off). Packages now xz-9 extreme both formats
  (was zstd-default deb / xz-6 pacman; costs CI CPU, ~65 MB RAM to
  decompress on device). Measured release assets: `.deb`
  112,073,460 bytes, `.pkg.tar.xz` 112,048,944 bytes (~112 MB each,
  vs ~123 MB / ~116 MB on termux.2 — about 11 MB smaller deb).
  Patch 0013 stubs not device-verified yet.

## 19.8.6-termux.2 — 2026-12-20

- Fix daemon/browser attach on Android: hard links are denied on
  Termux `/data`, so daemon token publish (and cross-device file move)
  now fall back to an exclusive write/copy when `link` fails with
  EACCES/EPERM/EXDEV/ENOTSUP/EOPNOTSUPP (patch 0012). Device-verified
  end-to-end 2026-12-20: omp browser tool opened https://example.com
  headless on this release (daemon token created by the fallback:
  64 bytes, mode 600).
- Fix browser detection: Termux x11 Chromium is
  `$PREFIX/bin/chromium-browser` (launcher script), not
  `$PREFIX/bin/chromium` (patch 0011). Headless launch
  device-verified 2026-12-20 (`--headless=new --no-sandbox
  --disable-gpu --disable-dev-shm-usage --dump-dom`, exit 0).

## 19.8.6-termux.1 — 2026-12-20

- oh-my-pi 19.8.6 (upstream `d2bc257`); 11-patch series applies cleanly.

## 19.8.4-termux.1 — 2026-12-19

- oh-my-pi 19.8.4 (upstream `8894f6f`); 11-patch series applies cleanly.
- Browser tool: auto-detect Termux x11 Chromium (patch 0011).

- CI/release workflow overhaul: plan → build → publish jobs (only the
  publish job holds a write token; the build job that runs upstream
  code is read-only), actions pinned to commit SHAs with Dependabot
  updates, categorized release notes (Added/Fixed/Changed/… from
  commit subjects, upstream update, install commands, asset table),
  tag↔pins consistency check, and idempotent release publishing.
  A failed build no longer opens an issue — the log tail lands in the
  run summary and `build.log` is uploaded as an artifact.
- Installer hosted on GitHub Pages
  (https://jamesandrs.github.io/omp-termux/install.sh, landing page +
  install.sh only, deployed by pages.yml on installer changes). The
  package repository itself stays on GitHub Releases
  (`releases/latest/download`, unlimited download bandwidth).
  Installer uses `apt` (not `pkg`) and automatically installs the
  recommended tools: git, ripgrep, fd, termux-api.
- Daily upstream check moved to 00:00 UTC (was 03:17 UTC).
  NDK r27c → r30 (current LTS), Node pinned to the LTS line
  (`lts/*`, Node 26) in CI.

## 19.8.3-termux.1 — 2026-12-19

- oh-my-pi 19.8.3 (upstream `15fa4ca`); 10-patch series applies cleanly,
  no anchor drift.

## 19.8.2-termux.1 — 2026-12-18

Initial release. Device-validated on Termux (Android arm64).

- Native bionic build of oh-my-pi 19.8.2: official Android Bun runtime
  template + Rust natives cross-compiled for `aarch64-linux-android`
  (NDK, API 28+), zero glibc dependencies.
- 10-patch Termux series: natives loader embedded-tag handling, Termux
  shell paths, Android platform branches, bionic libc fixes
  (`AT_EACCESS`, inotify, procfs, `mkfifoat`, `getnameinfo`, termios,
  PTY), clipboard/desktop gating, compile-target defines.
- Packaging: Termux `.deb` (`omp`, aarch64, apt/pkg) +
  `omp-<ver>-1-aarch64.pkg.tar.xz` (termux-pacman) + `SHA256SUMS`;
  package-manager formats only. Both archives validated before
  shipping (`dpkg-deb --info/--contents`; pacman `xz -t` + exact
  `.PKGINFO` size).
- One-command installer auto-detecting apt/pkg vs termux-pacman,
  registering the matching flat repo served as GitHub Release assets
  via `releases/latest/download`, direct-download
  fallback mode.
- Daily scheduled workflow: auto-release when upstream oh-my-pi
  publishes a newer version; apt+pacman repo indices ship as release
  assets (packages exceed GitHub's 100 MB git limit, so no gh-pages).
