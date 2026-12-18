# Porting notes — blocker matrix

State of each oh-my-pi subsystem on Termux (Android arm64, bionic).
Update this file as CI/device results land; do not claim support that has
not been observed on a device.

| Area | Status | Notes |
|---|---|---|
| JS runtime (Bun) | pipeline ready, device check pending | Official `bun-linux-aarch64-android` as compile template. Watch the opencode-termux #23 class: Bun 1.4.2 segfaulted on bionic at TUI startup; omp pins 1.4.4. First device run must cover TUI start, not just `--version`. |
| Rust natives compile | compiling in CI, iterating | First CI run (2026-12-18) cross-compiled most crates for `aarch64-linux-android` and failed in `omp-vfs` on missing `libc::AT_EACCESS` for Android — fixed by patch 0004. `cargo -p omp-natives --target aarch64-linux-android`, NDK clang, profile `ci`. C deps (tree-sitter grammars, pcre2, onig, opus, zstd) build via cc-rs against the NDK. |
| Rust `cfg(target_os = "linux")` | audit pending | ~676 sites. Desktop-only gates (X11/Wayland/D-Bus/AT-SPI in `crates/natives`) must stay linux-only — those deps are already target-gated in Cargo.toml. Kernel-API gates bionic satisfies (procfs, inotify, PTY, signals, seccomp?) should become `any(linux, android)` as compile errors surface them; each change lands as a numbered patch. |
| `arboard` clipboard (Rust) | risk | Unconditional dep with `wayland-data-control`. If it fails to build/run on Android, gate it off for android and rely on the JS `termux-clipboard-*` path (already upstream). |
| Voice / WebRTC (`omp-voice`, opus, rtc) | risk | Pure-Rust WebRTC + C opus. Audio capture/playback backends are linux/windows/macOS gated; expect "unavailable" on Termux, must not crash startup. |
| Embeddings (`fastembed`, `onnxruntime-node`) | unsupported for now | External on-demand install fetches glibc bindings. Must degrade to a clear error on Termux; a bionic onnxruntime build is future work. |
| Tiny models / STT (sherpa-onnx) | unsupported for now | Same glibc-binding problem (`sherpa-onnx-linux-arm64`). |
| Browser tool | degraded | No desktop Chrome/Chromium on Termux; puppeteer paths should report unavailable. |
| Desktop automation | unavailable | X11/Wayland/AT-SPI; correctly excluded on Android. |
| Clipboard (JS) | supported upstream | `termux-clipboard-get/set` when `TERMUX_VERSION` set; needs Termux:API app + `pkg install termux-api`. |
| Grep/glob/edit/shell tools | expected to work | Native Rust implementations, no external `rg`/`fd` download. Embedded bash engine avoids `/bin/bash` dependence. |
| Self-update | intentionally unsupported | `android-arm64` is not an upstream release tag; update via omp-termux releases. |
| Credential vault | patched | Treated as headless (patch 0003); credentials stay in omp's own store. |
| PTY / TUI | device check pending | Termux soft keyboard cannot send shift+tab (see opencode-termux notes); document omp keybind overrides once tested. |

## Release gates

1. CI build green; `verify-artifact.sh` passes (bionic, no glibc).
2. On-device: `omp --version`, `omp --help`, TUI starts, one real prompt
   round-trip, bash tool runs a command, file edit tool writes a file.
3. `tools/probe-device.sh` output attached to the release notes.
