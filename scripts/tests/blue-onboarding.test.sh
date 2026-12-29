#!/usr/bin/env bash
# Blue must not affect shared reconciliation until its overlay is enabled.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/repo" "$tmp/bin"
cp -R "$root/apps" "$root/environments" "$root/platform" "$root/scripts" "$tmp/repo/"
env_file="$tmp/repo/environments/prod/kustomization.yaml"
overlay='- ../../apps/blue-xchange/overlays/prod'
sed -i "\#^$overlay\$#d" "$env_file"

cat > "$tmp/bin/curl" <<'MOCK'
#!/usr/bin/env bash
cat >/dev/null
[[ "${!#}" == https://ghcr.io/token ]] && echo '{"token":"t"}' || echo "${!#}" >> "$LOG"
MOCK
cat > "$tmp/bin/kubectl-mock" <<'MOCK'
#!/usr/bin/env bash
case "$*" in
  *blue-prod*deployments*|*deployments*blue-prod*) echo 'blue-worker|1|1|1' ;;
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

# Not enabled: other apps ignore Blue; its own lane reports maintenance.
if packages all | grep blue-xchange >/dev/null; then
  echo "An unreleased Blue image must not gate shared reconciliation." >&2
  exit 1
fi
packages blue-xchange | grep blue-xchange/worker >/dev/null
health all > "$tmp/health.log"
if grep -q blue-prod "$tmp/health.log"; then
  echo "Shared health must ignore blue-prod before enablement." >&2
  exit 1
fi
health blue-xchange >/dev/null
grep -Fxq health_state=maintenance "$tmp/out"

# Enabled: Blue is a normal production workload.
echo "$overlay" >> "$env_file"
packages all | grep blue-xchange/worker >/dev/null
health all | grep blue-prod >/dev/null
health blue-xchange >/dev/null
grep -Fxq health_state=healthy "$tmp/out"
echo "Blue staged onboarding tests passed."
