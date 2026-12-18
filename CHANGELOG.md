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
- Packaging: Termux `.deb` (`omp`, aarch64, apt/pkg) +
  `omp-<ver>-1-aarch64.pkg.tar.xz` (termux-pacman) + `SHA256SUMS`;
  package-manager formats only. Both archives validated before
  shipping (`dpkg-deb --info/--contents`; pacman `xz -t` + exact
  `.PKGINFO` size).
- One-command installer auto-detecting apt/pkg vs termux-pacman,
  registering the matching repo on one GitHub Pages site
  (`https://jamesandrs.github.io/omp-termux`), direct-download
  fallback mode.
- Daily scheduled workflow: auto-release when upstream oh-my-pi
  publishes a newer version; apt+pacman repos on GitHub Pages
  accumulate all published versions.
