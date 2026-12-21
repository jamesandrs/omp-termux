#!/usr/bin/env bash
set -euo pipefail
# resolve-upstream.sh — print the LATEST upstream oh-my-pi version+commit.
# Purely latest-driven (Jayden 2026-12-21): no manually pinned version
# is consulted. Latest = max(GitHub releases/latest, highest semver
# tag) — the tag leg matters when upstream publishes tags without
# releases (laravel/cli releases/latest went stale at v0.2.7 while
# tags reached v0.5.5), and it is also the API-rate-limit fallback.
# pins.sh is only the offline fallback / generated record of the last
# released version; never hand-bump it.
#
# Env:
#   RESOLVE_VERSION        resolve this exact version instead of latest
#                          (tag builds: the tag names the version)
#   UPSTREAM_RELEASE_JSON  saved API "latest release" JSON (mock; when
#                          set, ls-remote is skipped unless UPSTREAM_TAGS
#                          is also set, so tests stay offline)
#   UPSTREAM_TAGS          mock tag list (whitespace separated)
#   UPSTREAM_TAG_COMMIT    pre-resolved tag commit (skips ls-remote)
#   UPSTREAM_RAW_DIR       dir with raw upstream files (mock, vite/laravel)
#   UPSTREAM_API_URL       API endpoint override
#   GH_TOKEN               optional, raises API rate limit
#
# Output: eval-able OMP_VERSION=<x.y.z> / OMP_COMMIT=<sha>
source "$(dirname "$0")/lib/common.sh"

require_cmd python3
candidates=()
version="${RESOLVE_VERSION:-}"
if [[ -z "$version" ]]; then
  api_url="${UPSTREAM_API_URL:-https://api.github.com/repos/can1357/oh-my-pi/releases/latest}"
  json=""
  if [[ -n "${UPSTREAM_RELEASE_JSON:-}" ]]; then
    [[ -f "$UPSTREAM_RELEASE_JSON" ]] || die "UPSTREAM_RELEASE_JSON not found: $UPSTREAM_RELEASE_JSON"
    json="$(cat "$UPSTREAM_RELEASE_JSON")"
  else
    require_cmd curl
    auth=()
    [[ -n "${GH_TOKEN:-}" ]] && auth=(-H "Authorization: Bearer $GH_TOKEN")
    json="$(curl -fsSL "${auth[@]}" -H 'Accept: application/vnd.github+json' "$api_url" 2>/dev/null || true)"
  fi
  if [[ -n "$json" ]]; then
    rel_tag="$(printf '%s' "$json" | python3 -c \
      'import json,sys; print(json.load(sys.stdin).get("tag_name",""))' 2>/dev/null || true)"
    [[ "$rel_tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] && candidates+=("${rel_tag#v}")
  fi
  # Highest semver tag leg (skipped only in pure-mock mode).
  tags=""
  if [[ -n "${UPSTREAM_TAGS:-}" ]]; then
    tags="$(printf '%s\n' $UPSTREAM_TAGS)"
  elif [[ -z "${UPSTREAM_RELEASE_JSON:-}" ]]; then
    require_cmd git
    tags="$(git ls-remote --tags "$OMP_REPO" 'refs/tags/v*' 2>/dev/null \
      | sed 's|.*refs/tags/||; s|\^{}$||' | sort -u || true)"
  fi
  if [[ -n "$tags" ]]; then
    top_tag="$(printf '%s\n' "$tags" | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1 || true)"
    [[ -n "$top_tag" ]] && candidates+=("${top_tag#v}")
  fi
  [[ ${#candidates[@]} -gt 0 ]] || die "could not resolve latest upstream oh-my-pi release/tag"
  version="$(printf '%s\n' "${candidates[@]}" | sort -V | tail -1)"
fi
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "unexpected upstream version: $version"
tag="v$version"

commit="${UPSTREAM_TAG_COMMIT:-}"
if [[ -z "$commit" ]]; then
  require_cmd git
  commit="$(git ls-remote "$OMP_REPO" "refs/tags/$tag^{}" | cut -f1)"
  [[ -n "$commit" ]] || commit="$(git ls-remote "$OMP_REPO" "refs/tags/$tag" | cut -f1)"
fi
[[ "$commit" =~ ^[0-9a-f]{40}$ ]] || die "could not resolve commit for upstream tag $tag"

printf 'OMP_VERSION=%s\nOMP_COMMIT=%s\n' "$version" "$commit"
