# AGENTS.md

Termux-only overlay for oh-my-pi. Read `docs/architecture.md` and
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
- **Test locally before pushing**: GitHub Actions minutes are the maintainer's budget. Reproduce and verify fixes on the local cross toolchain (`cargo check -p omp-natives --target aarch64-linux-android` with NDK, patch series applied) before committing/pushing; CI is manual-dispatch only and confirms, it does not debug.
- **Honest status**: `docs/porting-notes.md` distinguishes pipeline-ready
  from device-verified. Do not claim a subsystem works on Termux until it
  has been observed on a device.

## Commands

```bash
make build     # fetch + patch + natives + compile + verify (needs NDK)
make package   # .deb + tarball + SHA256SUMS
make test      # shell unit tests
```
