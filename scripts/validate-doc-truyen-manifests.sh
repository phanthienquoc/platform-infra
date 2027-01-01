#!/usr/bin/env bash
# Rejects Doc Truyen manifests that could run two queue owners, go public without
# a login, or deploy before a first image was promoted.
set -euo pipefail

root="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
rendered="$(kubectl kustomize "$root/apps/doc-truyen/overlays/prod")"

fail() {
  echo "::error::$*" >&2
  exit 1
}

[[ "$(grep -c '^  replicas: [01]$' <<< "$rendered")" == 2 && "$(grep -c '^  replicas: ' <<< "$rendered")" == 2 ]] ||
  fail "nghe and tai-chu must each run 0 or 1 replica."
[[ "$(grep -c '^    type: Recreate$' <<< "$rendered")" == 2 ]] || fail "Every Doc Truyen workload must use Recreate."
grep -A1 -- '- name: REQUIRE_AUTH$' <<< "$rendered" | grep -Fxq '          value: "1"' ||
  fail "The public app must require a login."
for name in AUTH_URL ALLOW_EMAILS; do
  grep -q -- "- name: $name\$" <<< "$rendered" || fail "The public app must sign in through MrCute ID with an allowlist ($name)."
done
if grep -Eq '^kind: (HorizontalPodAutoscaler|Secret)$' <<< "$rendered"; then
  fail "Doc Truyen must not be autoscaled and must not contain Secret objects."
fi

images="$(sed -nE 's/^ +image: (ghcr.+)/\1/p' <<< "$rendered" | sort -u)"
[[ "$images" =~ ^ghcr\.io/phanthienquoc/doc-truyen/app@sha256:[0-9a-f]{64}$ ]] ||
  fail "Doc Truyen containers must all use one digest-pinned app image, got: $images"

enabled=false
if grep -Fxq -- '- ../../apps/doc-truyen/overlays/prod' "$root/environments/prod/kustomization.yaml"; then
  enabled=true
  [[ ! "$images" =~ @sha256:0{64}$ ]] || fail "Promote a first Doc Truyen release before enabling its production overlay."
fi
echo "Doc Truyen manifest contract passed (enabled=$enabled)."
