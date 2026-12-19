# Contributing

Thanks for helping [oh-my-pi](https://github.com/can1357/oh-my-pi) (`omp`) run on Termux. A few house rules keep this repo
sane and the maintainer's GitHub Actions budget intact:

## Ground rules

- **One target**: Android arm64 (bionic, API >= 28). No glibc/musl/proot
  variants, no x86_64 Termux builds. Distribution is package-manager
  formats only: `.deb` (apt/pkg) + `.pkg.tar.xz` (termux-pacman), both
  flat repos served as GitHub Release assets via
  `releases/latest/download` (no gh-pages: packages exceed the 100 MB
  git file limit; Pages hosts only the installer).
- **Fail loud, never silent-skip**: a patch that does not apply, a missing
  Android Bun asset, an invalid `.deb`, or a glibc DT_NEEDED aborts the
  build. Shipping a binary that cannot start on Termux is the failure
  mode this repo exists to prevent.
- **Test locally before pushing**: Actions minutes are the maintainer's
  budget. Reproduce and verify fixes on a local cross toolchain
  (`cargo check -p omp-natives --target aarch64-linux-android` with the
  NDK and patch series applied) before committing. CI is manual-dispatch
  (plus a daily upstream check) and confirms; it does not debug.
- **Honest status**: do not claim a subsystem works on Termux until it
  has been observed on a device. Update `docs/porting-notes.md`.

## Patches

- Patches are minimal and anchored to the pinned upstream tree
  (`scripts/lib/pins.sh`). Prefer mapping Android onto upstream's linux
  paths over renaming platform tags.
- Number new patches sequentially (`patches/NNNN-*.patch`) and document
  every one in `patches/README.md` (what + why).
- Verify the full series applies cleanly to a pristine pinned tree and
  `./tests/run.sh` passes before opening a PR.

## Bug reports

Use the bug report template and attach `tools/probe-device.sh` output
plus the relevant `~/.omp/logs/` file. Device model, Android version,
and Termux version matter — bionic behavior varies by Android release.
