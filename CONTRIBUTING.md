# Contributing / development guide

This repo is a Termux-only overlay for
[oh-my-pi](https://github.com/can1357/oh-my-pi) (`omp`): it fetches the
pinned upstream tree, applies `patches/`, cross-compiles the Rust
natives for bionic, compiles the JS bundle with the official Android
Bun, and packages the result as Termux `.deb` + `.pkg.tar.xz`. There is
no omp source in this repo — upstream code lives in `build/oh-my-pi/`
after `make fetch` and is never committed.

Read `docs/architecture.md` and `docs/porting-notes.md` before changing
the build.

## Prerequisites (Linux x86_64 host)

- **Bun**, exactly the version in `scripts/lib/pins.sh` (`BUN_VERSION`).
  Host Bun and the Android Bun compile template must match, or the
  embedded bytecode/runtime versions diverge. `scripts/build.sh` warns
  on mismatch.
- **Rust via rustup** — the channel comes from upstream's
  `rust-toolchain.toml` inside the fetched tree; the
  `aarch64-linux-android` target is added by `scripts/build-natives.sh`.
- **Android NDK** at the `NDK_VERSION` in `scripts/lib/pins.sh`
  (r30 LTS), with `ANDROID_NDK_HOME` pointing at it.
- `git`, `make`, `dpkg-deb`, `xz` (packaging validation gates).

## Development loop

```bash
make test      # shell unit tests; no upstream tree, no network — run first
export ANDROID_NDK_HOME=/path/to/android-ndk-r30
make fetch     # clone pinned oh-my-pi into build/oh-my-pi
make patch     # apply patches/ (fail loud on anchor drift)
make natives   # cross-compile pi_natives for aarch64-linux-android
make build     # full pipeline: fetch + patch + deps + natives + compile + verify
make package   # .deb + .pkg.tar.xz + SHA256SUMS under dist/
make clean     # remove build/ and dist/
```

Outputs: binary at `build/artifacts/<OMP_VERSION>/omp`, packages in
`dist/`. `build/` and `dist/` are generated; never commit them.

For a Rust-only change, the fast gate is a cross-check inside the
fetched tree (there is no `Cargo.toml` at this repo's root, so running
cargo here does nothing):

```bash
make patch
cd build/oh-my-pi
cargo check -p omp-natives --target aarch64-linux-android
```

That needs the NDK linker environment `scripts/build-natives.sh` sets
up; if linking errors appear, `make natives` is the authoritative gate.

## Ground rules

- **One target**: Android arm64 (bionic, API >= 28). No glibc/musl/proot
  variants, no x86_64 Termux builds. Distribution is package-manager
  formats only: `.deb` (apt) + `.pkg.tar.xz` (termux-pacman), flat repos
  served as GitHub Release assets via `releases/latest/download`
  (packages exceed the 100 MB git file limit, so no gh-pages branch;
  GitHub Pages hosts only the installer landing page + `install.sh`,
  deployed by `pages.yml`). Installer and docs use `apt`, not `pkg`.
- **Fail loud, never silent-skip**: a patch that does not apply, a
  missing Android Bun asset, an invalid `.deb`, or a glibc DT_NEEDED
  aborts the build. Shipping a binary that cannot start on Termux is
  the failure mode this repo exists to prevent.
- **Test locally before pushing**: Actions minutes are the maintainer's
  budget. Reproduce and verify fixes locally first; CI confirms, it
  does not debug. Build triggers are manual dispatch, release tags
  (`v*-termux.*`), and the daily 00:00 UTC upstream check — commits
  never build. No `actions/cache` storage; CI failures never open
  issues (log tail in the run summary + `build.log` artifact).
- **Honest status**: do not claim a subsystem works on Termux until it
  has been observed on a device. Update `docs/porting-notes.md`.
- **Purely latest upstream, no manual pins**: builds and the daily
  check resolve the latest upstream release at run time
  (`scripts/resolve-upstream.sh`: max of releases/latest and the
  highest semver tag). `scripts/lib/pins.sh` (oh-my-pi version/commit, Bun version, NDK, API level) is only the
  generated record / offline fallback the workflow commits back —
  never hand-bump it. A new upstream version still means rebasing
  `patches/` if anchors drift (build fails loud, publishes nothing)
  and re-running device gates.

## Patches

- Patches are minimal and anchored to the resolved upstream tree.
  Prefer mapping Android onto upstream's linux paths over renaming
  platform tags.
- Number new patches sequentially (`patches/NNNN-*.patch`) and
  document every one in `patches/README.md` (what + why) —
  `tests/run.sh` fails on an undocumented patch.
- Verify the full series applies cleanly to a pristine pinned tree
  (`make clean && make patch`) and `make test` passes before opening
  a PR.

## Releases

Tag `v<OMP_VERSION>-termux.<PKGREL>` (or let the daily upstream check
do it). The workflow builds, packages, generates the apt/pacman repo
indices, and publishes everything as release assets together, so
`releases/latest/download` always serves matching indices + packages.
Manual dispatch builds an artifact only, unless `publish_release` is
checked.

## Bug reports

Use the bug report template and attach `tools/probe-device.sh` output
plus the relevant `~/.omp/logs/` file. Device model, Android version,
and Termux version matter — bionic behavior varies by Android release.
