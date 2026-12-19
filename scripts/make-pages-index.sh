#!/usr/bin/env bash
set -euo pipefail
# make-pages-index.sh <site-dir> <version> <pkgrel>
#
# Write the landing page for the GitHub Pages package repo. The site
# root doubles as the flat apt repo and the termux-pacman repo
# (Packages/Release + omp-termux.db* + the packages themselves sit
# next to index.html), deployed from the build artifact — never
# committed to a gh-pages branch, so the 100 MB git file limit does
# not apply. Published site stays well under the 1 GB Pages limit
# (both packages together are ~240 MB).
site_dir="${1:?usage: make-pages-index.sh <site-dir> <version> <pkgrel>}"
version="${2:?usage: make-pages-index.sh <site-dir> <version> <pkgrel>}"
pkgrel="${3:?usage: make-pages-index.sh <site-dir> <version> <pkgrel>}"
mkdir -p "$site_dir"

assets=""
for f in "$site_dir"/*; do
  [[ -f "$f" ]] || continue
  name="$(basename "$f")"
  [[ "$name" == "index.html" ]] && continue
  size="$(du -h "$f" | cut -f1)"
  assets+="      <li><a href=\"${name}\">${name}</a> (${size})</li>"$'\n'
done

cat > "$site_dir/index.html" <<EOF
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>omp-termux package repository</title>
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
<p>oh-my-pi (<code>omp</code>) for Termux on Android arm64, served as a
flat apt + termux-pacman package repository from GitHub Pages.
Current release: <strong>${version}-termux.${pkgrel}</strong>.</p>
<h2>Install</h2>
<pre>curl -fsSL https://raw.githubusercontent.com/jamesandrs/omp-termux/main/install.sh | sh</pre>
<p>Or register the repository manually:</p>
<pre># apt/pkg — \$PREFIX/etc/apt/sources.list.d/omp-termux.list
deb [trusted=yes arch=aarch64] https://jamesandrs.github.io/omp-termux/ ./

# termux-pacman — \$PREFIX/etc/pacman.conf
[omp-termux]
SigLevel = Optional TrustAll
Server = https://jamesandrs.github.io/omp-termux</pre>
<p>Upgrade later with <code>pkg upgrade omp</code> or
<code>pacman -Syu omp</code>. Source and releases:
<a href="https://github.com/jamesandrs/omp-termux">github.com/jamesandrs/omp-termux</a>.</p>
<h2>Repository files</h2>
<ul>
${assets}</ul>
</body>
</html>
EOF
echo "make-pages-index: wrote $site_dir/index.html (${version}-termux.${pkgrel})"
