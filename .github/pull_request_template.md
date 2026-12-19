## What

<!-- Summary of the change. Link issues. -->

## Verification (local first — CI minutes are the maintainer's budget)

- [ ] Patch series applies cleanly to the pinned upstream tree
- [ ] `./tests/run.sh` passes
- [ ] `cargo check -p omp-natives --target aarch64-linux-android` passes inside `build/oh-my-pi` (Rust changes), or `make natives`
- [ ] New patches documented in `patches/README.md`
- [ ] Device-tested on Termux, or explicitly not (say which)
