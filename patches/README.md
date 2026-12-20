# Patch series

Applied in filename order to the pinned [oh-my-pi](https://github.com/can1357/oh-my-pi) tree (`scripts/lib/pins.sh`)
by `scripts/apply-patches.sh`. Every patch must apply cleanly or already be
applied; anything else aborts the build.

| Patch | What | Why |
|---|---|---|
| `0001-natives-loader-android.patch` | `packages/natives/native/loader-state.js`: map `process.platform === "android"` to the `linux` platform tag; `/proc` holder probe also runs on Android | Android Bun reports `"android"`, so the loader looked for `pi_natives.android-arm64.node` and rejected the platform as unsupported. The bionic addon is embedded under the `linux-arm64` tag. |
| `0002-termux-shell-paths.patch` | `packages/utils/src/procmgr.ts` shell search paths gain `$PREFIX/bin`; `resolve-config-value.ts` runs command-backed config values via `$PREFIX/bin/sh` and enables the subreaper on Android | Termux has no `/bin` or `/usr/bin`; shells live in `/data/data/com.termux/files/usr/bin`. |
| `0003-android-platform-branches.patch` | `init-xdg` accepts Android; credential vault treats Android as headless | Both gated on `platform === "linux"`; Android is Linux-like for XDG dirs and has no desktop secret vault to prompt. |
| `0004-vfs-at-eaccess-android.patch` | `crates/vfs/src/fs.rs`: define `AT_EACCESS` locally on Android | Bionic's `faccessat` honours `AT_EACCESS` (0x200) but the `libc` crate does not expose the constant for Android; first CI cross-compile failed in `omp-vfs` (issue #2). |
| `0005-xfs-inotify-rm-watch-android.patch` | `crates/xfs/src/watch/inotify.rs`: cast watch descriptor with `as _` | Bionic/libc declares `inotify_rm_watch(fd, wd: u32)` on Android vs `i32` on Linux; CI failed in `omp-xfs` (issue #3). |

| `0006-builtins-android-proc-rsync.patch` | `crates/builtins`: widen procfs snapshot gates to `any(linux, android)`; `mkfifoat` via `mknodat(S_IFIFO)` on Android; `getnameinfo` length cast | Android has /proc + pidfd like Linux but the snapshot impls were linux-gated while callers are unconditional (issue #5, 15 errors); bionic has no `mkfifoat`; its `getnameinfo` takes `usize` host length. |
| `0007-natives-clipboard-android.patch` | `crates/natives`: gate `arboard` off Android; `clipboard_android.rs` reports unavailable | arboard has no Android backend (compile error in the crate itself). JS layer falls back to `termux-clipboard-*`. |

| `0008-shell-android-proctree-tty.patch` | `crates/shell`: widen proctree/proc platform gates to Android; tty `VDSUSP`/`VSTATUS` excluded, `VSWTC`/`VDISABLE=0` included; `getnameinfo` cast | pidfd/procfs platform impls were linux-gated while callers are unconditional; bionic termios matches Linux here (no VDSUSP/VSTATUS, VSWTC present, `_POSIX_VDISABLE` is 0). |

| `0009-natives-desktop-pty-android.patch` | `crates/natives`: Android `EscapeMonitor` is `Infallible`/none, `AxHandle::Unsupported` variant, PTY `TIOCSCTTY` ioctl cast | Desktop automation has no Android backend; the lease/ax types were empty on Android so matches/fields broke. PTY controlling-terminal ioctl takes `c_int` request on bionic like Linux. |
| `0010-compile-target-with-executable-path.patch` | `packages/coding-agent/scripts/compile-binary.ts`: pass both `executablePath` and `target` to `Bun.build` compile | They were mutually exclusive upstream. Without `target`, the `process.platform`/`process.arch` defines baked into the bundle default to the build host (`linux-x64`), so on device the natives loader looked for `pi_natives.linux-x64.node` (first device run, 2026-12-18). With `target: bun-linux-arm64-android` + Android Bun template they bake as `android`/`arm64`. |
| `0011-browser-chromium-android.patch` | `packages/coding-agent/src/tools/browser/launch.ts`: treat `android` like `linux` in system Chromium search, add `$PREFIX/bin/chromium-browser` (x11 launcher script; no `$PREFIX/bin/chromium` exists on Termux), `$PREFIX/bin/chromium` as fallback | Upstream only searched darwin/linux/win32, so on Termux the browser tool found no Chromium and Chrome for Testing ships no android/arm64 build. With the Termux x11 repo's `chromium` package installed (`apt install x11-repo chromium`), omp auto-detects `chromium-browser` (explicit `$PREFIX` candidate, since the daemon env PATH may not include `$PREFIX/bin`); `PUPPETEER_EXECUTABLE_PATH` still wins. |
| `0012-daemon-token-hard-link-fallback.patch` | `packages/coding-agent/src/daemon/client.ts`: token publish falls back to exclusive `wx` write (mode 0600) when `fs.link` fails EACCES/EPERM/EXDEV/ENOTSUP/EOPNOTSUPP; `src/utils/atomic-file.ts`: `moveFileAcrossDevices` falls back to `copyFileSync` with `COPYFILE_EXCL` | Hard links are denied on Android/Termux `/data` (device-verified 2026-12-20: EACCES linking the daemon token in `~/.omp/run/daemon/`, symlinks/writes OK), so the browser/daemon attach never came up. Device-verified 2026-12-20 on v19.8.6-termux.2: token absent before upgrade, omp browser tool opened https://example.com headless after, token confirmed 64 bytes mode 600. EEXIST race semantics preserved (existing token wins, loop re-reads). The remaining `fs.link` in `tools/computer/worker.ts` is desktop-automation-only, gated off Android (patch 0009), so it is left alone. |

Rust-side Android fixes land here too as the cross-compile surfaces them
(`cfg(target_os = "linux")` gates that bionic can satisfy become
`any(target_os = "linux", target_os = "android")`; desktop-only gates —
X11/Wayland/D-Bus — stay linux-only). See `docs/porting-notes.md`.
