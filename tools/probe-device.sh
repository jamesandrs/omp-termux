#!/data/data/com.termux/files/usr/bin/sh
# probe-device.sh — collect a Termux device report for omp-termux issues.
# Run on the phone:  sh probe-device.sh 2>&1 | tee probe.txt
set -u

echo "== uname =="
uname -a
echo "== android =="
getprop ro.build.version.release 2>/dev/null | sed 's/^/release: /'
getprop ro.build.version.sdk 2>/dev/null | sed 's/^/sdk: /'
getprop ro.product.model 2>/dev/null | sed 's/^/model: /'
echo "== termux =="
echo "TERMUX_VERSION=${TERMUX_VERSION:-unset}"
echo "PREFIX=${PREFIX:-unset}"
echo "HOME=$HOME"
echo "SHELL=${SHELL:-unset}"
echo "TMPDIR=${TMPDIR:-unset}"
command -v pkg >/dev/null 2>&1 && pkg list-installed 2>/dev/null | grep -E '^(git|ripgrep|fd|termux-api|nodejs|bun|rust)/' || true
echo "== omp =="
if command -v omp >/dev/null 2>&1; then
  command -v omp
  omp --version 2>&1 || echo "omp --version FAILED ($?)"
  timeout 20 omp --help >/dev/null 2>&1 && echo "omp --help OK" || echo "omp --help FAILED ($?)"
else
  echo "omp not on PATH"
fi
echo "== natives cache =="
ls -la "$HOME/.omp/natives" 2>/dev/null || echo "(no ~/.omp/natives)"
