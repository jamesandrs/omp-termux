#!/data/data/com.termux/files/usr/bin/sh
# install.sh — install omp-termux into Termux.
#
#   curl -fsSL https://jamesandrs.github.io/omp-termux/install.sh | sh
#
# Auto-detects the package manager: termux-pacman if pacman is set up,
# otherwise apt. Either way exactly one repository is registered, and
# the recommended tools (git, ripgrep, fd, termux-api) are installed
# automatically alongside omp:
# the flat apt/pacman repo served as GitHub Release assets via
# releases/latest/download (indices and packages together, unlimited
# download bandwidth; GitHub Pages hosts only this installer), so
# upgrades are just
# `apt upgrade omp` or `pacman -Syu omp`.
#
#   --apt      force apt mode
#   --pacman   force termux-pacman mode
#   --direct   fallback: download the .deb / .pkg.tar.xz from the GitHub
#              release, verify SHA-256, install the file directly
#   --browser  also install Chromium from the Termux x11 repo (~670 MB)
#              so omp's browser tool works; combinable with the above.
#              Apt mode only (x11-repo is an apt repo package).
#              Equivalent: OMP_TERMUX_BROWSER=1
#
# Env: OMP_TERMUX_VERSION=<x.y.z>      pin a version
#      OMP_TERMUX_REPO=<url>           override the repo base URL
#      OMP_TERMUX_INSTALL_MODE=auto|apt|pacman|direct
set -eu

REPO="jamesandrs/omp-termux"
PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
SITE="${OMP_TERMUX_REPO:-https://github.com/jamesandrs/omp-termux/releases/latest/download}"
MODE="${OMP_TERMUX_INSTALL_MODE:-auto}"
# Recommended tools omp shells out to; installed automatically.
EXTRAS="git ripgrep fd termux-api"
BROWSER="${OMP_TERMUX_BROWSER:-0}"
for arg in "$@"; do
  case "$arg" in
    --apt) MODE="apt" ;;
    --pacman) MODE="pacman" ;;
    --direct) MODE="direct" ;;
    --browser) BROWSER=1 ;;
    *) printf 'Error: unknown argument: %s (want --apt, --pacman, --direct or --browser)\n' "$arg" >&2; exit 1 ;;
  esac
done

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

# Termux-only: refuse anywhere else instead of dropping a bionic binary
# onto a glibc system (or vice versa).
case "$(uname -s)" in
  Linux) ;;
  *) die "omp-termux only supports Termux on Android (uname -s: $(uname -s))" ;;
esac
case "$(uname -m)" in
  aarch64|arm64) ;;
  *) die "omp-termux is arm64-only (uname -m: $(uname -m))" ;;
esac
[ -d "$PREFIX/bin" ] || die "Termux prefix not found: $PREFIX (is this Termux?)"

# termux-pacman is set up when pacman exists and its config is present.
have_pacman() {
  command -v pacman >/dev/null 2>&1 && [ -f "$PREFIX/etc/pacman.conf" ]
}
if [ "$MODE" = "auto" ]; then
  if have_pacman; then MODE="pacman"; else MODE="apt"; fi
fi

install_apt() {
  command -v apt >/dev/null 2>&1 || die "apt not found — is this Termux?"
  sources_dir="$PREFIX/etc/apt/sources.list.d"
  mkdir -p "$sources_dir"
  # trusted=yes: the repo is unsigned (no GPG key to manage on-device).
  # Integrity still comes from HTTPS transport plus the per-package
  # MD5/SHA256 hashes in the Packages index, which apt verifies.
  printf 'deb [trusted=yes arch=aarch64] %s/ ./\n' "$SITE" \
    > "$sources_dir/omp-termux.list"
  printf '==> apt source: %s\n' "$sources_dir/omp-termux.list"
  apt update
  # shellcheck disable=SC2086 # EXTRAS is a fixed word list
  if [ -n "${OMP_TERMUX_VERSION:-}" ]; then
    apt install -y "omp=$OMP_TERMUX_VERSION" $EXTRAS
  else
    apt install -y omp $EXTRAS
  fi
  printf 'Upgrade later with: apt upgrade omp\n'
}

install_pacman() {
  have_pacman || die "termux-pacman not set up (no pacman / $PREFIX/etc/pacman.conf)"
  conf="$PREFIX/etc/pacman.conf"
  if grep -q '^\[omp-termux\]' "$conf"; then
    printf '==> pacman repo already registered in %s\n' "$conf"
  else
    # SigLevel TrustAll: unsigned repo (see apt trusted=yes rationale);
    # integrity from HTTPS + SHA256 in the sync db desc entries.
    {
      printf '\n[omp-termux]\n'
      printf 'SigLevel = Optional TrustAll\n'
      printf 'Server = %s\n' "$SITE"
    } >> "$conf"
    printf '==> pacman repo registered in %s\n' "$conf"
  fi
  # shellcheck disable=SC2086 # EXTRAS is a fixed word list
  if [ -n "${OMP_TERMUX_VERSION:-}" ]; then
    pacman -Sy --noconfirm "omp=$OMP_TERMUX_VERSION-1" $EXTRAS
  else
    pacman -Sy --noconfirm omp $EXTRAS
  fi
  printf 'Upgrade later with: pacman -Syu omp\n'
}

install_direct() {
  command -v curl >/dev/null 2>&1 || die "curl is required: apt install curl"
  version="${OMP_TERMUX_VERSION:-}"
  if [ -z "$version" ]; then
    latest_url="$(curl -fsSLI -o /dev/null -w '%{url_effective}' \
      "https://github.com/$REPO/releases/latest")" \
      || die "could not resolve latest $REPO release (none published yet?)"
    tag="${latest_url##*/}"
    version="${tag#v}"
    version="${version%-termux.*}"
    [ -n "$version" ] && [ "$version" != "$tag" ] || die "unexpected release tag: $tag"
  fi
  if have_pacman; then
    asset="omp-${version}-1-aarch64.pkg.tar.xz"
  else
    asset="omp_${version}_aarch64.deb"
  fi
  base="https://github.com/$REPO/releases/download/v${version}-termux.1"
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  printf '==> downloading %s %s\n' "$REPO" "$version"
  curl -fsSL "$base/$asset" -o "$tmp/$asset" \
    || die "download failed: $base/$asset"
  curl -fsSL "$base/SHA256SUMS" -o "$tmp/SHA256SUMS" \
    || die "download failed: $base/SHA256SUMS"
  expected="$(grep " $asset\$" "$tmp/SHA256SUMS" | cut -d' ' -f1 || true)"
  [ -n "$expected" ] || die "$asset not listed in SHA256SUMS"
  actual="$(sha256sum "$tmp/$asset" | cut -d' ' -f1)"
  [ "$actual" = "$expected" ] || die "SHA-256 mismatch for $asset (want $expected, got $actual)"
  # shellcheck disable=SC2086 # EXTRAS is a fixed word list
  if have_pacman; then
    pacman -U --noconfirm "$tmp/$asset"
    pacman -Sy --noconfirm $EXTRAS
  else
    apt install -y "$tmp/$asset"
    apt update
    apt install -y $EXTRAS
  fi
  printf '==> installed from %s\n' "$asset"
}

case "$MODE" in
  apt) install_apt ;;
  pacman) install_pacman ;;
  direct) install_direct ;;
  *) die "unknown install mode: $MODE (want auto, apt, pacman or direct)" ;;
esac

if [ "$BROWSER" = "1" ]; then
  if have_pacman && [ "$MODE" != "apt" ]; then
    die "--browser needs apt (x11-repo is an apt repo package); rerun with --apt --browser, or install Chromium manually"
  fi
  printf '==> installing Chromium from the Termux x11 repo (~670 MB)\n'
  apt install -y x11-repo
  apt update
  apt install -y chromium
  printf 'Browser tool ready: omp auto-detects %s/bin/chromium-browser\n' "$PREFIX"
fi

"$PREFIX/bin/omp" --version \
  || die "installed omp failed to run — please report with tools/probe-device.sh output"
printf 'Installed recommended tools: %s\n' "$EXTRAS"
