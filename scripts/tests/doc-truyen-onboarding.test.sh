#!/usr/bin/env bash
# Doc Truyen must not affect shared reconciliation until its overlay is enabled.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/repo" "$tmp/bin"
cp -R "$root/apps" "$root/environments" "$root/platform" "$root/scripts" "$tmp/repo/"
env_file="$tmp/repo/environments/prod/kustomization.yaml"
overlay='- ../../apps/doc-truyen/overlays/prod'
sed -i "\#^$overlay\$#d" "$env_file"

cat > "$tmp/bin/curl" <<'MOCK'
#!/usr/bin/env bash
cat >/dev/null
[[ "${!#}" == https://ghcr.io/token ]] && echo '{"token":"t"}' || echo "${!#}" >> "$LOG"
MOCK
cat > "$tmp/bin/kubectl-mock" <<'MOCK'
#!/usr/bin/env bash
case "$*" in
  *doc-truyen-prod*deployments*|*deployments*doc-truyen-prod*) echo 'nghe|1|1|1' ;;
  *deployments*) echo 'other|1|1|1' ;;
  *) echo 'pod||Running|true:: ' ;;
esac
MOCK
chmod +x "$tmp/bin/curl" "$tmp/bin/kubectl-mock"

packages() {
  : > "$tmp/log"
  (cd "$tmp/repo" && env PATH="$tmp/bin:$PATH" LOG="$tmp/log" GHCR_USERNAME=u GHCR_TOKEN=t TARGET_APP="$1" \
    bash scripts/validate-ghcr-pull-access.sh >/dev/null </dev/null)
  cat "$tmp/log"
}
health() {
  : > "$tmp/out"
  (cd / && env HEALTH_GATE_KUBECTL_BIN="$tmp/bin/kubectl-mock" GITHUB_OUTPUT="$tmp/out" TARGET_APP="$1" \
    bash "$tmp/repo/scripts/verify-workload-health.sh")
}

# Not enabled: other apps ignore Doc Truyen; its own lane reports maintenance.
if packages all | grep doc-truyen >/dev/null; then
  echo "An unreleased Doc Truyen image must not gate shared reconciliation." >&2
  exit 1
fi
packages doc-truyen | grep doc-truyen/app >/dev/null
health all > "$tmp/health.log"
if grep -q doc-truyen-prod "$tmp/health.log"; then
  echo "Shared health must ignore doc-truyen-prod before enablement." >&2
  exit 1
fi
health doc-truyen >/dev/null
grep -Fxq health_state=maintenance "$tmp/out"

# Enabled: Doc Truyen is a normal production workload.
echo "$overlay" >> "$env_file"
packages all | grep doc-truyen/app >/dev/null
health all | grep doc-truyen-prod >/dev/null
health doc-truyen >/dev/null
grep -Fxq health_state=healthy "$tmp/out"
echo "Doc Truyen staged onboarding tests passed."
