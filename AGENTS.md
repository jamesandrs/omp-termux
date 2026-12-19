# AGENTS.md

Termux-only overlay for [oh-my-pi](https://github.com/can1357/oh-my-pi). Read `docs/architecture.md` and
`docs/porting-notes.md` before changing the build.

## Rules

- **One target**: Android arm64 (bionic, API >= 28). No glibc/musl/proot
  variants, no x86_64 Termux builds.
- **Fail loud, never silent-skip**: a patch that does not apply, a missing
  Android Bun asset, or a glibc DT_NEEDED aborts the build. Shipping a
  binary that cannot start on Termux is the failure mode this repo exists
  to prevent.
- **Pins are deliberate**: `scripts/lib/pins.sh` (oh-my-pi commit, Bun
  version, NDK, API level). Host Bun == Android Bun version, always.
  Bumping oh-my-pi means rebasing `patches/` and re-running device gates.
- **Patches stay minimal and anchored**: prefer mapping Android onto
  upstream's linux paths over renaming platform tags. Document every patch
  in `patches/README.md`.
- **Generated output is not source**: `build/`, `dist/`, artifacts and
  packages are disposable; never commit them.
- **Test locally before pushing**: GitHub Actions minutes are the maintainer's budget. Reproduce and verify fixes on the local cross toolchain before committing/pushing; CI confirms, it does not debug. Rust gate runs inside the fetched tree (`cd build/oh-my-pi && cargo check -p omp-natives --target aarch64-linux-android`, NDK env from `scripts/build-natives.sh`; no Cargo.toml at repo root). Triggers are manual dispatch, release tags (`v*-termux.*`), and the daily 00:00 UTC upstream check — commits never build. No `actions/cache`; CI failures never open issues.
- **Honest status**: `docs/porting-notes.md` distinguishes pipeline-ready
  from device-verified. Do not claim a subsystem works on Termux until it
  has been observed on a device. (First device validation: 19.8.2,
  2026-12-18; see `docs/porting-notes.md` for current state.)
- **Package-manager formats only**: `.deb` (apt/pkg) + `.pkg.tar.xz`
  (termux-pacman), flat repos served as GitHub Release assets via
  `releases/latest/download` (indices + packages together, unlimited
  bandwidth; packages exceed GitHub's 100 MB git limit so no gh-pages
  branch; GitHub Pages hosts only the installer landing page +
  install.sh, deployed by pages.yml; unsigned:
  `trusted=yes` / `SigLevel = Optional TrustAll`). No plain archive
  duplicating the packages. `.deb` must pass
  `dpkg-deb --info`/`--contents`; pacman pkg must pass `xz -t` with
  `.PKGINFO` size = exact payload bytes, payload at
  `data/data/com.termux/files/usr/bin/omp`.
- **Auto-release**: daily schedule checks [`can1357/oh-my-pi`](https://github.com/can1357/oh-my-pi)
  (`scripts/check-upstream.sh`); newer upstream bumps pins, builds,
  releases, updates both repos, commits the bump. Patch drift fails the
  run and publishes nothing (no issue opened) — never force a release past a failed patch.

## Commands

Prereqs: Bun == `BUN_VERSION` pin, rustup (channel from upstream
`rust-toolchain.toml`), NDK `NDK_VERSION` pin with `ANDROID_NDK_HOME`
set, `dpkg-deb`/`xz`. Full guide: `CONTRIBUTING.md`.

```bash
make test      # shell unit tests (no upstream tree, no network)
make build     # fetch + patch + natives + compile + verify (needs NDK)
make package   # .deb + pacman pkg + SHA256SUMS under dist/
```
