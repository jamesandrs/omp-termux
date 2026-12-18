# omp-termux — Termux-only build. See README.md / docs/architecture.md.
SHELL := /bin/bash

.PHONY: build package test fetch patch natives clean

build: ## fetch + patch + natives + compile + verify
	bash ./scripts/build.sh

package: ## .deb + pacman pkg + SHA256SUMS under dist/
	bash ./scripts/package.sh

fetch: ## clone pinned oh-my-pi tree
	bash ./scripts/fetch-upstream.sh

patch: fetch ## apply Termux patch series (fail loud on drift)
	bash ./scripts/apply-patches.sh

natives: patch ## cross-compile pi_natives for aarch64-linux-android
	bash ./scripts/build-natives.sh

test: ## shell unit tests (no upstream tree needed)
	bash ./tests/run.sh

clean: ## remove build/ and dist/ (keeps nothing generated)
	rm -rf build dist
