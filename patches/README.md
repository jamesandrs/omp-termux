# Patch series

Applied in filename order to the pinned oh-my-pi tree (`scripts/lib/pins.sh`)
by `scripts/apply-patches.sh`. Every patch must apply cleanly or already be
applied; anything else aborts the build.

| Patch | What | Why |
|---|---|---|
| `0001-natives-loader-android.patch` | `packages/natives/native/loader-state.js`: map `process.platform === "android"` to the `linux` platform tag; `/proc` holder probe also runs on Android | Android Bun reports `"android"`, so the loader looked for `pi_natives.android-arm64.node` and rejected the platform as unsupported. The bionic addon is embedded under the `linux-arm64` tag. |
| `0002-termux-shell-paths.patch` | `packages/utils/src/procmgr.ts` shell search paths gain `$PREFIX/bin`; `resolve-config-value.ts` runs command-backed config values via `$PREFIX/bin/sh` and enables the subreaper on Android | Termux has no `/bin` or `/usr/bin`; shells live in `/data/data/com.termux/files/usr/bin`. |
| `0003-android-platform-branches.patch` | `init-xdg` accepts Android; credential vault treats Android as headless | Both gated on `platform === "linux"`; Android is Linux-like for XDG dirs and has no desktop secret vault to prompt. |
| `0004-vfs-at-eaccess-android.patch` | `crates/vfs/src/fs.rs`: define `AT_EACCESS` locally on Android | Bionic's `faccessat` honours `AT_EACCESS` (0x200) but the `libc` crate does not expose the constant for Android; first CI cross-compile failed in `omp-vfs` (issue #2). |
| `0005-xfs-inotify-rm-watch-android.patch` | `crates/xfs/src/watch/inotify.rs`: cast watch descriptor with `as _` | Bionic/libc declares `inotify_rm_watch(fd, wd: u32)` on Android vs `i32` on Linux; CI failed in `omp-xfs` (issue #3). |

Rust-side Android fixes land here too as the cross-compile surfaces them
(`cfg(target_os = "linux")` gates that bionic can satisfy become
`any(target_os = "linux", target_os = "android")`; desktop-only gates —
X11/Wayland/D-Bus — stay linux-only). See `docs/porting-notes.md`.
