#!/usr/bin/env bash
set -euo pipefail
# make-pages-index.sh <site-dir> <version> <pkgrel>
#
# Write the GitHub Pages landing page. Pages hosts only the installer
# (index.html + install.sh, a few KB); the package repository itself
# (indices + .deb/.pkg.tar.xz) stays on GitHub Releases, served via
# releases/latest/download — unlimited download bandwidth, and the
# indices and packages always come from the same release together.
site_dir="${1:?usage: make-pages-index.sh <site-dir> <version> <pkgrel>}"
version="${2:?usage: make-pages-index.sh <site-dir> <version> <pkgrel>}"
pkgrel="${3:?usage: make-pages-index.sh <site-dir> <version> <pkgrel>}"
mkdir -p "$site_dir"

cat > "$site_dir/index.html" <<EOF
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>omp-termux — oh-my-pi for Termux</title>
<style>
  body { font-family: system-ui, sans-serif; margin: 2rem auto; max-width: 44rem; padding: 0 1rem; line-height: 1.5; }
  code, pre { background: #f0f0f0; border-radius: 4px; }
  code { padding: 0.1em 0.3em; }
  pre { padding: 0.8rem; overflow-x: auto; }
  @media (prefers-color-scheme: dark) {
    body { background: #111; color: #eee; }
    code, pre { background: #222; }
    a { color: #7ab8ff; }
  }
</style>
</head>
<body>
<h1>omp-termux</h1>
<p><a href="https://github.com/can1357/oh-my-pi">oh-my-pi</a> (<code>omp</code>) for Termux on Android arm64 — native
bionic build, apt and termux-pacman packages, auto-updates with
upstream. Current release: <strong>${version}-termux.${pkgrel}</strong>.</p>
<h2>Install</h2>
<h3>Installation script (recommended)</h3>
<pre>curl -fsSL https://jamesandrs.github.io/omp-termux/install.sh | sh</pre>
<p>Auto-detects apt vs termux-pacman and registers the omp-termux
repository (flat repo served from GitHub Releases).</p>
<h3>Installation script with browser tool</h3>
<pre>curl -fsSL https://jamesandrs.github.io/omp-termux/install.sh | sh -s -- --browser</pre>
<p>Also installs Camoufox from the bd-loser opencode-bionic apt
repository (~72 MiB download, ~294 MiB installed, apt modes only)
for omp's browser tool.</p>
<h3>Manual repository registration — apt</h3>
<p><code>\$PREFIX/etc/apt/sources.list.d/omp-termux.list</code>:</p>
<pre>deb [trusted=yes arch=aarch64] https://github.com/jamesandrs/omp-termux/releases/latest/download/ ./</pre>
<h3>Manual repository registration — termux-pacman</h3>
<p>Append to <code>\$PREFIX/etc/pacman.conf</code>:</p>
<pre>[omp-termux]
SigLevel = Optional TrustAll
Server = https://github.com/jamesandrs/omp-termux/releases/latest/download</pre>
<h3>Upgrade — apt</h3>
<pre>apt upgrade omp</pre>
<h3>Upgrade — termux-pacman</h3>
<pre>pacman -Syu omp</pre>
<p>Source and releases:
<a href="https://github.com/jamesandrs/omp-termux">github.com/jamesandrs/omp-termux</a>.</p>
</body>
</html>
EOF
echo "make-pages-index: wrote $site_dir/index.html (${version}-termux.${pkgrel})"
