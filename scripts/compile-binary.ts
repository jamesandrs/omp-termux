#!/usr/bin/env bun
/**
 * compile-binary.ts — compile omp for Termux using upstream's own
 * compileCodingAgent(), with two substitutions:
 *
 *   executablePath: the official Android (bionic) Bun binary, so the
 *                   produced ELF runs on Termux with zero glibc deps.
 *   native:         { platform: "linux", arch: "arm64" } — the tag the
 *                   bionic pi_natives addon is staged under (patch 0001
 *                   maps process.platform "android" onto it at runtime).
 *
 * Run with the host Bun (same version as the Android Bun) from anywhere;
 * OMP_SRC points at the patched upstream tree.
 */
import * as path from "node:path";

const srcDir = process.env.OMP_SRC;
const androidBun = process.env.ANDROID_BUN;
const outfile = process.env.OMP_OUTFILE;
if (!srcDir || !androidBun || !outfile) {
	console.error("Error: OMP_SRC, ANDROID_BUN and OMP_OUTFILE must be set");
	process.exit(1);
}

const { compileCodingAgent } = await import(
	path.join(srcDir, "packages/coding-agent/scripts/compile-binary.ts")
);

await compileCodingAgent({
	repoRoot: srcDir,
	entrypoint: path.join(srcDir, "packages/coding-agent/src/cli.ts"),
	outfile,
	native: { platform: "linux", arch: "arm64" },
	executablePath: androidBun,
	// Drives process.platform/arch defines in the bundle (patch 0010
	// makes target compose with executablePath). Without it they bake
	// as the build host's linux-x64 and the loader misses the addon.
	target: "bun-linux-arm64-android" as never,
	minifyIdentifiers: true,
	// Whitespace only (patch 0013): syntax minify stays off —
	// Function.toString semantics (puppeteer evaluate) must survive.
	minifyWhitespace: true,
});

console.log(`compiled: ${outfile}`);
