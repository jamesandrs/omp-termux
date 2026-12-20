# Porting notes — blocker matrix

State of each [oh-my-pi](https://github.com/can1357/oh-my-pi) subsystem on Termux (Android arm64, bionic).
Update this file as CI/device results land; do not claim support that has
not been observed on a device.

| Area | Status | Notes |
|---|---|---|
| JS runtime (Bun) | **device-verified 2026-12-18** | Official `bun-linux-aarch64-android` 1.4.4 as compile template; TUI starts and runs on the reference device. ([opencode-termux](https://github.com/Hope2333/opencode-termux) #23 class — Bun 1.4.2 bionic segfault — not observed on 1.4.4.) |
| Rust natives compile | **device-verified 2026-12-18** | Full `omp-natives` cross-compile + link for `aarch64-linux-android` (NDK clang, profile `ci`) green in CI and running on device. Local `cargo check` gate before any push. |
| Rust `cfg(target_os = "linux")` | covered for 19.8.2 | Compile-driven audit done via local cross-check: procfs/pidfd/inotify/PTY/termios gates widened to `any(linux, android)` (patches 0004–0006, 0008); desktop-only gates (X11/Wayland/D-Bus/AT-SPI) stay linux-only. New upstream versions may surface more; the daily auto-release fails loud instead of shipping (no issue opened). |
| `arboard` clipboard (Rust) | gated off (patch 0007) | No Android backend; native clipboard reports unavailable and the JS `termux-clipboard-*` path engages. |
| Voice / WebRTC (`omp-voice`, opus, rtc) | gated off (patch 0013, not device-verified) | No Android audio backend, so the crate (WebRTC/opus/sonora/rustls graph) no longer compiles for Termux; audio/live/desktop system-audio entry points report unavailable honestly. Local TTS (`ptts`) kept. |
| Embeddings (`fastembed`, `onnxruntime-node`) | unsupported for now | External on-demand install fetches glibc bindings. Must degrade to a clear error on Termux; a bionic onnxruntime build is future work. |
| Tiny models / STT (sherpa-onnx) | unsupported for now | Same glibc-binding problem (`sherpa-onnx-linux-arm64`). |
| Browser tool | **device-verified 2026-12-20** on v19.8.6-termux.2 (headless, via x11 Chromium patches 0011+0012) | Upstream Chromium search had no `android` case and Chrome for Testing ships no android/arm64 build. Patch treats android like linux + explicit `$PREFIX/bin/chromium-browser` candidate (x11 launcher script; device `ls` 2026-12-20 shows no `$PREFIX/bin/chromium`, only `chromedriver` and `chromium-browser`; explicit candidate matters because the daemon env PATH may not include `$PREFIX/bin`), `$PREFIX/bin/chromium` kept as fallback; install with `apt install x11-repo chromium` (~670 MB, not auto-installed). Headless device-verified 2026-12-20: `chromium-browser --headless=new --no-sandbox --disable-gpu --disable-dev-shm-usage --dump-dom https://example.com` exit 0 in ~2s (dbus/inotify ERROR lines are noise); headed still needs `$DISPLAY`/Termux:X11 (`chromium-browser -v` without a display exits). Device probe 2026-12-20: managed Chromium attach failed with EACCES linking the daemon token — hard links are denied on Android `/data` — fixed by patch 0012 (exclusive-write fallback) and device-verified end-to-end 2026-12-20: after upgrading to v19.8.6-termux.2 (token absent beforehand, so the fallback created it), omp's browser tool opened https://example.com and returned the title "Example Domain", correctly noting the page has no heading element; token file afterwards confirmed 64 bytes, mode 600. Scope: headless only; headed still needs Termux:X11/`$DISPLAY`, and the relay path is untested. |
| Desktop automation | unavailable | X11/Wayland/AT-SPI; correctly excluded on Android. |
| AST wasm grammars | gated off (patch 0013, not device-verified) | `omp-ast` built without its `wasm` feature on Android (wasmtime/cranelift out); 17 linked grammars work, ~39 minor on-demand languages are skipped and `wasmGrammarFor` returns `null` so no grammar downloads are attempted. |
| PDF page raster | native gated off (patch 0013, not device-verified) | `hayro` stubbed to error on Android; JS fallback chain pdftoppm → mutool → headless Chromium (device-verified browser) renders instead. PDF-to-Markdown (`pdf-inspector`) unchanged. |
| Package size | optimized (patch 0013, stubs not device-verified) | Dead-dep drop measured locally 2026-12-20: Android crate graph 673 → 540 names (133 removed, none added); JS whitespace minify on (syntax off); packages xz-9 extreme both formats (CI CPU cost, ~65 MB decompress RAM on device). Measured v19.8.6-termux.3 release assets (2026-12-20): `omp_19.8.6-3_aarch64.deb` 112,073,460 bytes, `omp-19.8.6-3-aarch64.pkg.tar.xz` 112,048,944 bytes (~112 MB each, vs ~123 MB deb / ~116 MB pacman on termux.2 — about 11 MB smaller deb). |
| Clipboard (JS) | supported upstream | `termux-clipboard-get/set` when `TERMUX_VERSION` set; needs Termux:API app + `apt install termux-api`. |
| Grep/glob/edit/shell tools | working on device | Native Rust implementations, no external `rg`/`fd` download. Embedded bash engine avoids `/bin/bash` dependence. |
| Self-update | intentionally unsupported | `android-arm64` is not an upstream release tag; update via `apt upgrade omp` / `pacman -Syu omp`. |
| Credential vault | patched | Treated as headless (patch 0003); credentials stay in omp's own store. |
| PTY / TUI | **device-verified 2026-12-18** | TUI starts and runs on the reference device. Termux soft keyboard cannot send shift+tab (see [opencode-termux](https://github.com/Hope2333/opencode-termux) notes); document keybind overrides as they surface. |

## Distribution

Package-manager formats only: `.deb` (apt/pkg) + `.pkg.tar.xz`
(termux-pacman), flat repos served as GitHub Release assets via
`releases/latest/download` (indices generated into dist/ by
`scripts/make-repos.sh`; no gh-pages — packages exceed the 100 MB git
limit and Pages bandwidth is soft-capped; Pages hosts only the
installer), archives validated before shipping
(`dpkg-deb --info/--contents`; pacman `xz -t` + exact `.PKGINFO` size).
Daily scheduled workflow auto-releases
new upstream [oh-my-pi](https://github.com/can1357/oh-my-pi) versions; patch drift fails the run and publishes
nothing (no issue opened). See `docs/architecture.md`.

## Release gates

1. CI build green; `verify-artifact.sh` passes (bionic, no glibc);
   `.deb` passes `dpkg-deb --info`/`--contents`, pacman pkg passes
   `xz -t` + `.PKGINFO` size gate.
2. On-device (first release of a version line): `omp --version`, TUI
   starts, one real prompt round-trip, bash + file-edit tools work.
   19.8.2 passed 2026-12-18.
3. `tools/probe-device.sh` output attached to the release notes.
