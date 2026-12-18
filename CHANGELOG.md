# Changelog

All notable omp-termux releases. Versions track upstream oh-my-pi;
`-termux.<n>` is the packaging revision.

## 19.8.2-termux.1 — 2026-12-18

Initial release. Device-validated on Termux (Android arm64).

- Native bionic build of oh-my-pi 19.8.2: official Android Bun runtime
  template + Rust natives cross-compiled for `aarch64-linux-android`
  (NDK, API 28+), zero glibc dependencies.
- 10-patch Termux series: natives loader embedded-tag handling, Termux
  shell paths, Android platform branches, bionic libc fixes
  (`AT_EACCESS`, inotify, procfs, `mkfifoat`, `getnameinfo`, termios,
  PTY), clipboard/desktop gating, compile-target defines.
- Packaging: Termux `.deb` (`omp`, aarch64) + release tarball +
  `SHA256SUMS`; `.deb` validated with `dpkg-deb --info/--contents`
  before shipping. apt/pkg only — no pacman package, by design.
- One-command installer registering a single APT source
  (`https://jamesandrs.github.io/omp-termux`), tarball fallback mode.
- Daily scheduled workflow: auto-release when upstream oh-my-pi
  publishes a newer version; APT repo on GitHub Pages accumulates all
  published versions.
