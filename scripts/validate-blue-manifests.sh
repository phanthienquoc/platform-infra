#!/usr/bin/env bash
# Rejects Blue manifests that could run two workers on one Telegram session,
# drop its persisted state, or deploy before a first image was promoted.
set -euo pipefail

root="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
rendered="$(kubectl kustomize "$root/apps/blue-xchange/overlays/prod")"

fail() {
  echo "::error::$*" >&2
  exit 1
}
require() {
  grep -Eq -- "$1" <<< "$rendered" || fail "$2"
}

require '^  replicas: [01]$' "blue-worker must run 0 or 1 replica."
require '^    type: Recreate$' "blue-worker must use the Recreate strategy."
require '^      terminationGracePeriodSeconds: 60$' "The grace period must cover the 45s order drain."
require '^        - app\.session_guard$' "The session guard initContainer is required."
require '^        readinessProbe:$' "The worker readiness probe is required."
require '^          claimName: blue-data$' "The worker must mount the persistent session volume."
if grep -Eq '^kind: HorizontalPodAutoscaler$' <<< "$rendered"; then
  fail "blue-worker must never be autoscaled."
fi

images="$(sed -nE 's/^ +image: //p' <<< "$rendered" | sort -u)"
[[ "$images" =~ ^ghcr\.io/phanthienquoc/blue-xchange/worker@sha256:[0-9a-f]{64}$ ]] ||
  fail "Blue containers must all use one digest-pinned worker image, got: $images"

enabled=false
if grep -Fxq -- '- ../../apps/blue-xchange/overlays/prod' "$root/environments/prod/kustomization.yaml"; then
  enabled=true
  [[ ! "$images" =~ @sha256:0{64}$ ]] || fail "Promote a first Blue release before enabling its production overlay."
fi
echo "Blue manifest contract passed (enabled=$enabled)."
