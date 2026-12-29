#!/usr/bin/env bun
/**
 * compile-binary.ts — compile omp for Termux using upstream's own
 * compileCodingAgent(), with three substitutions:
 *
 *   executablePath: the official Android (bionic) Bun binary, so the
 *                   produced ELF runs on Termux with zero glibc deps.
 *   native:         { platform: "linux", arch: "arm64" } — the tag the
 *                   bionic pi_natives addon is staged under (patch 0001
 *                   maps process.platform "android" onto it at runtime).
 *   plugins:        the playwright-core transform below (patch 0014):
 *                   Camoufox is Android's only browser, driven through
 *                   playwright-core's Firefox/Juggler protocol, and
 *                   playwright-core must survive Bun compile for the
 *                   android target.
 *
 * Run with the host Bun (same version as the Android Bun) from anywhere;
 * OMP_SRC points at the patched upstream tree.
 */
import * as fs from "node:fs";
import { createRequire } from "node:module";
import * as path from "node:path";

const srcDir = process.env.OMP_SRC;
const androidBun = process.env.ANDROID_BUN;
const outfile = process.env.OMP_OUTFILE;
if (!srcDir || !androidBun || !outfile) {
	console.error("Error: OMP_SRC, ANDROID_BUN and OMP_OUTFILE must be set");
	process.exit(1);
}

// Camoufox's Juggler peer range is playwright-core <1.63; the exact pin is
// deliberate (device-verified 1.62.1). A drifted install must fail the
// build here, not on device.
const PLAYWRIGHT_CORE_VERSION = "1.62.1";
const requireFromSrc = createRequire(path.join(srcDir, "package.json"));
let pwPackageJson: string;
try {
	pwPackageJson = requireFromSrc.resolve("playwright-core/package.json");
} catch {
	console.error(
		"Error: playwright-core is not installed in OMP_SRC (patch 0014 adds it to the catalog); run bun install there first",
	);
	process.exit(1);
}
const pwRoot = path.dirname(pwPackageJson);
const pwVersion = (JSON.parse(fs.readFileSync(pwPackageJson, "utf8")) as { version?: string }).version;
if (pwVersion !== PLAYWRIGHT_CORE_VERSION) {
	console.error(
		`Error: playwright-core ${pwVersion ?? "(unknown)"} installed, need exactly ${PLAYWRIGHT_CORE_VERSION} ` +
			"(Camoufox Juggler peer range <1.63)",
	);
	process.exit(1);
}

// playwright-core reads its own package.json (version) at import and
// browsers.json in the Registry constructor, via
// require(path.join(packageRoot, "...")) where packageRoot derives from
// __dirname. Bun compile embeds the build host's absolute __dirname, so on
// device that require hits a nonexistent host path (spike device FAIL
// 2026-12-29). Inline both JSON files as literals and point the remaining
// __dirname joins at the bunfs root so no host path is ever read. Remaining
// libPath()/binPath fs uses (browser download fork, electron loader, trace
// viewer, dashboard, cli, webp wasm) are off the firefox-launch path; they
// resolve under /$bunfs/root and fail legibly if ever reached, instead of
// reading host paths.
//
// `process.platform` is rewritten to "linux" inside playwright-core files
// ONLY: Bun compile inlines it as a literal ("android" on target) and
// playwright-core eagerly throws `Unsupported platform: android` at import
// (computeDefaultCacheDirectory). A runtime spoof cannot work — it is
// dead-code-eliminated. A global define would break omp's own android
// branches, so the rewrite is per-file via onLoad, scoped to the resolved
// playwright-core root.
const inlineJson: Record<string, string> = {
	"package.json": fs.readFileSync(pwPackageJson, "utf8"),
	"browsers.json": fs.readFileSync(path.join(pwRoot, "browsers.json"), "utf8"),
};
const counts = { transformed: 0, platform: 0, inlined: 0, dirname: 0, scriptDirectory: 0, scriptName: 0, bidiStubbed: 0, puppeteerStubbed: 0 };

const playwrightTransform: Bun.BunPlugin = {
	name: "playwright-core-android",
	setup(build) {
		// Patch 0015: puppeteer-core is dead weight on Android — Camoufox is
		// the only browser (patch 0014 gates every CDP kind unreachable) and
		// the only runtime imports left are tab-worker's helpers plus the
		// dynamic launch import. Stub the whole package (and chromium-bidi,
		// which only puppeteer/playwright BiDi paths used) out of the
		// Termux bundle; stubs throw legibly if ever reached. Type-only
		// imports are erased before resolution and never hit this.
		build.onResolve({ filter: /^puppeteer-core(\/.*)?$/ }, args => {
			counts.puppeteerStubbed++;
			return { path: args.path, namespace: "puppeteer-core-stub" };
		});
		build.onLoad({ filter: /.*/, namespace: "puppeteer-core-stub" }, () => ({
			contents: `
				const unavailable = () => {
					throw new Error(
						"puppeteer-core is stubbed out of the Termux build: Camoufox " +
							"(playwright-core/Juggler) is Android's only browser",
					);
				};
				class JSHandle {}
				class TimeoutError extends Error {}
				class CSSQueryHandler {}
				const puppeteer = { launch: unavailable, connect: unavailable };
				module.exports = {
					default: puppeteer,
					JSHandle,
					TimeoutError,
					CSSQueryHandler,
					PUPPETEER_REVISIONS: {},
					stringifyFunction: fn => (typeof fn === "string" ? fn : fn.toString()),
					getQueryHandlerAndSelector: selector => ({ QueryHandler: CSSQueryHandler, updatedSelector: selector }),
				};
			`,
			loader: "js",
		}));
		build.onResolve({ filter: /^chromium-bidi(\/.*)?$/ }, args => {
			counts.bidiStubbed++;
			return { path: args.path, namespace: "chromium-bidi-stub" };
		});
		build.onLoad({ filter: /.*/, namespace: "chromium-bidi-stub" }, () => ({
			contents: `
				const unavailable = () => {
					throw new Error(
						"chromium-bidi is stubbed out of the Termux build: Playwright's BiDi-over-CDP path " +
							"is Chromium-only and Camoufox launches over Juggler",
					);
				};
				class MapperCdpConnection { constructor() { unavailable(); } }
				module.exports = {
					BidiServer: { createAndStart: unavailable },
					MapperCdpConnection,
					default: { BidiServer: { createAndStart: unavailable }, MapperCdpConnection },
				};
			`,
			loader: "js",
		}));
		build.onLoad({ filter: /\.(js|mjs|cjs)$/ }, async args => {
			if (!args.path.startsWith(pwRoot + path.sep)) return undefined;
			let source = await fs.promises.readFile(args.path, "utf8");
			const before = source;
			counts.platform += source.split("process.platform").length - 1;
			source = source.replaceAll("process.platform", '"linux"');
			source = source.replace(
				/require\([\w$.]+\.join\(packageRoot,\s*"(package\.json|browsers\.json)"\)\)/g,
				(_match, file: string) => {
					counts.inlined++;
					return `(${inlineJson[file]})`;
				},
			);
			// Targeted only: a blanket __dirname replacement breaks string
			// literals mentioning it (utilsBundle colors.setTheme message).
			source = source.replace(/\.(join|resolve)\(__dirname,/g, (match, fn: string) => {
				counts.dirname++;
				return `.${fn}("/$bunfs/root/lib",`;
			});
			if (source.includes('scriptDirectory = __dirname + "/";')) counts.scriptDirectory++;
			source = source.replace('scriptDirectory = __dirname + "/";', 'scriptDirectory = "/$bunfs/root/lib/";');
			if (source.includes("_scriptName = __filename;")) counts.scriptName++;
			source = source.replace("_scriptName = __filename;", '_scriptName = "/$bunfs/root/lib/coreBundle.js";');
			if (source === before) return undefined;
			counts.transformed++;
			return { contents: source, loader: "js" };
		});
	},
};

const { compileCodingAgent } = await import(path.join(srcDir, "packages/coding-agent/scripts/compile-binary.ts"));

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
	// Function.toString semantics (evaluate serialization) must survive.
	minifyWhitespace: true,
	plugins: [playwrightTransform],
});

// Fail loud when the transform anchors drift: a silently untransformed
// playwright-core compiles fine and dies on device at import. Counts are
// floors, not exact (splitting may load a file once per chunk graph);
// 1.62.1 has 6 transformed files, 4 JSON requires, 6 __dirname joins and
// one scriptDirectory/_scriptName anchor each.
const floors = { transformed: 1, platform: 1, inlined: 1, dirname: 1, scriptDirectory: 1, scriptName: 1, bidiStubbed: 1, puppeteerStubbed: 1 };
for (const [name, floor] of Object.entries(floors)) {
	const count = counts[name as keyof typeof counts];
	if (count < floor) {
		console.error(
			`Error: playwright-core transform anchor drifted: ${name} rewrote ${count} time(s), expected at least ${floor} ` +
				`(all counts: ${JSON.stringify(counts)}). The binary at ${outfile} must not ship.`,
		);
		process.exit(1);
	}
}

console.log(`compiled: ${outfile} (playwright-core transform: ${JSON.stringify(counts)})`);
