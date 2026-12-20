#!/usr/bin/env bash
set -euo pipefail
# resolve-upstream.sh — print OMP_VERSION/OMP_COMMIT for the latest
# can1357/oh-my-pi GitHub release, so builds auto-detect upstream
# instead of relying on a manual pins.sh bump. pins.sh remains the
# offline fallback and the record of the last released version.
#
# Env (same mocks as check-upstream.sh):
#   UPSTREAM_RELEASE_JSON  saved API "latest release" JSON (no network)
#   UPSTREAM_API_URL       API endpoint override
#   UPSTREAM_TAG_COMMIT    pre-resolved tag commit (skips ls-remote)
#   GH_TOKEN               optional, raises API rate limit
#
# Output: OMP_VERSION=<x.y.z> and OMP_COMMIT=<sha> lines (eval-able).
source "$(dirname "$0")/lib/common.sh"

api_url="${UPSTREAM_API_URL:-https://api.github.com/repos/can1357/oh-my-pi/releases/latest}"

if [[ -n "${UPSTREAM_RELEASE_JSON:-}" ]]; then
  [[ -f "$UPSTREAM_RELEASE_JSON" ]] || die "UPSTREAM_RELEASE_JSON not found: $UPSTREAM_RELEASE_JSON"
  json="$(cat "$UPSTREAM_RELEASE_JSON")"
else
  require_cmd curl
  auth=()
  [[ -n "${GH_TOKEN:-}" ]] && auth=(-H "Authorization: Bearer $GH_TOKEN")
  json="$(curl -fsSL "${auth[@]}" -H 'Accept: application/vnd.github+json' "$api_url" 2>/dev/null || true)"
  if [[ -z "$json" ]]; then
    # API rate-limited/unreachable: fall back to the highest version
    # tag via git ls-remote (no API quota). Upstream tags every
    # release v<x.y.z>, so this matches the latest release.
    require_cmd git
    tag="$(git ls-remote --tags "$OMP_REPO" 'refs/tags/v*' \
      | sed 's|.*refs/tags/||; s|\^{}$||' | sort -uV | tail -1)"
    [[ -n "$tag" ]] || die "failed to query upstream releases: $api_url"
    json="{\"tag_name\":\"$tag\"}"
  fi
fi

require_cmd python3
tag="$(printf '%s' "$json" | python3 -c \
  'import json,sys; print(json.load(sys.stdin).get("tag_name",""))')" \
  || die "could not parse upstream release JSON"
[[ -n "$tag" ]] || die "upstream release JSON has no tag_name"
version="${tag#v}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "unexpected upstream tag: $tag"

commit="${UPSTREAM_TAG_COMMIT:-}"
if [[ -z "$commit" ]]; then
  require_cmd git
  commit="$(git ls-remote "$OMP_REPO" "refs/tags/$tag^{}" | cut -f1)"
  [[ -n "$commit" ]] || commit="$(git ls-remote "$OMP_REPO" "refs/tags/$tag" | cut -f1)"
fi
[[ "$commit" =~ ^[0-9a-f]{40}$ ]] || die "could not resolve commit for upstream tag $tag"

printf 'OMP_VERSION=%s\nOMP_COMMIT=%s\n' "$version" "$commit"
