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
#   --browser  also install Camoufox (the only browser omp-termux
#              supports; ~72 MiB download, ~294 MiB installed) from
#              the bd-loser opencode-bionic apt repository so omp's
#              browser tool works; combinable with the above.
#              Apt modes only (--apt, auto resolving to apt, or
#              --direct on an apt device): termux-pacman has no
#              Camoufox package, so pacman modes fail before
#              anything is installed. The repository key is
#              fingerprint-verified and registered with signed-by
#              (no curl|bash repo-setup script).
#              Equivalent: OMP_TERMUX_BROWSER=1
#
# Env: OMP_TERMUX_VERSION=<x.y.z>      pin a version
#      OMP_TERMUX_REPO=<url>           override the repo base URL
#      OMP_TERMUX_INSTALL_MODE=auto|apt|pacman|direct
#      OMP_TERMUX_BROWSER=0|1          same as --browser when 1
set -eu

REPO="jamesandrs/omp-termux"
PREFIX="${PREFIX:-/data/data/com.termux/files/usr}"
SITE="${OMP_TERMUX_REPO:-https://github.com/jamesandrs/omp-termux/releases/latest/download}"
MODE="${OMP_TERMUX_INSTALL_MODE:-auto}"
# Recommended tools omp shells out to; installed automatically.
EXTRAS="git ripgrep fd termux-api"
BROWSER="${OMP_TERMUX_BROWSER:-0}"
# Camoufox apt repository (bd-loser opencode-bionic). The signing key
# is fetched directly, fingerprint-verified below, and pinned to this
# one source via signed-by; no repo-setup script is ever piped to sh.
CAMOUFOX_REPO="https://bd-loser.github.io/opencode-bionic"
CAMOUFOX_KEY_URL="https://bd-loser.github.io/opencode-bionic/opencode-bionic.gpg"
CAMOUFOX_KEY_FINGERPRINT="668F96651895B29277ADB5FC9439E5CB6EDA8600"

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

for arg in "$@"; do
  case "$arg" in
    --apt) MODE="apt" ;;
    --pacman) MODE="pacman" ;;
    --direct) MODE="direct" ;;
    --browser) BROWSER=1 ;;
    *) die "unknown argument: $arg (want --apt, --pacman, --direct or --browser)" ;;
  esac
done

# Validate mode/browser combination before platform checks and before
# dispatch, so an unsupported combination fails without installing
# anything (and is testable on a non-Termux host).
case "$BROWSER" in
  0|1) ;;
  *) die "OMP_TERMUX_BROWSER must be 0 or 1 (got: $BROWSER)" ;;
esac
case "$MODE" in
  auto|apt|pacman|direct) ;;
  *) die "unknown install mode: $MODE (want auto, apt, pacman or direct)" ;;
esac

# termux-pacman is set up when pacman exists and its config is present.
have_pacman() {
  command -v pacman >/dev/null 2>&1 && [ -f "$PREFIX/etc/pacman.conf" ]
}

if [ "$BROWSER" = "1" ]; then
  case "$MODE" in
    apt) ;;
    pacman)
      die "--browser needs apt: Camoufox is only packaged in the bd-loser opencode-bionic apt repository; termux-pacman mode cannot install it (nothing was installed). Rerun with --apt --browser" ;;
    auto|direct)
      if have_pacman; then
        die "--browser needs apt: Camoufox is only packaged in the bd-loser opencode-bionic apt repository; termux-pacman mode cannot install it (nothing was installed). Rerun with --apt --browser"
      fi
      ;;
  esac
fi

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

install_browser() {
  command -v apt >/dev/null 2>&1 || die "apt not found — --browser needs apt (Camoufox is apt-only)"
  printf '==> installing Camoufox from the bd-loser opencode-bionic apt repository (~72 MiB download, ~294 MiB installed)\n'
  # x11-repo provides Camoufox's gtk3/X11 dependencies; curl fetches
  # the repository key and gnupg verifies its fingerprint. All three
  # are idempotent apt installs.
  apt install -y x11-repo curl gnupg
  browser_tmp="$(mktemp -d)"
  # Clean up this temp dir and any direct-mode temp dir on exit.
  trap 'rm -rf "${tmp:-}" "${browser_tmp:-}"' EXIT
  mkdir -p "$browser_tmp/gnupg"
  chmod 700 "$browser_tmp/gnupg"
  curl -fsSL "$CAMOUFOX_KEY_URL" -o "$browser_tmp/opencode-bionic.gpg" \
    || die "download failed: $CAMOUFOX_KEY_URL"
  # Exact fingerprint equality, fail loud: the set of primary-key
  # fingerprints in the downloaded key must be exactly the pinned one
  # (subkey fingerprints are ignored). Nothing is registered on
  # mismatch.
  fingerprint="$(GNUPGHOME="$browser_tmp/gnupg" gpg --batch --show-keys \
    --with-fingerprint --with-colons "$browser_tmp/opencode-bionic.gpg" 2>/dev/null \
    | awk -F: '$1 == "pub" { want = 1; next } $1 == "fpr" && want { print $10; want = 0 }')"
  [ "$fingerprint" = "$CAMOUFOX_KEY_FINGERPRINT" ] \
    || die "Camoufox repository key fingerprint mismatch (want $CAMOUFOX_KEY_FINGERPRINT, got ${fingerprint:-none}); refusing to register $CAMOUFOX_REPO"
  keyring="$PREFIX/etc/apt/keyrings/opencode-bionic.gpg"
  sources_dir="$PREFIX/etc/apt/sources.list.d"
  mkdir -p "$PREFIX/etc/apt/keyrings" "$sources_dir"
  cp "$browser_tmp/opencode-bionic.gpg" "$keyring"
  chmod 644 "$keyring"
  printf 'deb [arch=aarch64 signed-by=%s] %s stable main\n' "$keyring" "$CAMOUFOX_REPO" \
    > "$sources_dir/opencode-bionic.list"
  printf '==> apt source: %s (signed-by %s)\n' "$sources_dir/opencode-bionic.list" "$keyring"
  apt update
  apt install -y camoufox
  [ -x "$PREFIX/opt/camoufox/camoufox-bin" ] \
    || die "camoufox package installed but $PREFIX/opt/camoufox/camoufox-bin is missing or not executable"
  "$PREFIX/bin/camoufox" --version \
    || die "installed camoufox failed to run: $PREFIX/bin/camoufox --version"
  printf 'Browser tool ready: Camoufox at %s/bin/camoufox\n' "$PREFIX"
}

case "$MODE" in
  apt) install_apt ;;
  pacman) install_pacman ;;
  direct) install_direct ;;
  *) die "unknown install mode: $MODE (want auto, apt, pacman or direct)" ;;
esac

if [ "$BROWSER" = "1" ]; then
  install_browser
fi

"$PREFIX/bin/omp" --version \
  || die "installed omp failed to run — please report with tools/probe-device.sh output"
printf 'Installed recommended tools: %s\n' "$EXTRAS"
