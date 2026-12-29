#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
sha=0123456789abcdef0123456789abcdef01234567

jq -n --arg sha "$sha" '{action: "blue-release-requested", client_payload: {
  app: "blue-xchange", release: ("prod-v1.2.3-" + $sha),
  worker_digest: ("sha256:" + ("a" * 64)), source_run_id: "42", source_run_attempt: "1",
  source_workflow_path: ".github/workflows/wf-03-blue-production-deploy.yml",
  source_event: "workflow_dispatch", source_head_sha: $sha}}' > "$tmp/event.json"
bash "$root/scripts/verify-blue-dispatch-payload.sh" "$tmp/event.json" >/dev/null

for mutation in \
  '.action = "tce-release-requested"' \
  'del(.client_payload)' \
  'del(.client_payload.worker_digest)' \
  '.client_payload.extra = "x"' \
  '.client_payload.app = "tce-dashboard"' \
  '.client_payload.worker_digest = "latest"' \
  '.client_payload.source_run_id = 42' \
  '.client_payload.source_event = "push"' \
  '.client_payload.source_workflow_path = "other.yml"' \
  '.client_payload.release = "prod-v1.2.3-" + ("b" * 40)'; do
  jq "$mutation" "$tmp/event.json" > "$tmp/bad.json"
  if bash "$root/scripts/verify-blue-dispatch-payload.sh" "$tmp/bad.json" >/dev/null 2>&1; then
    echo "Expected Blue payload rejection: $mutation" >&2
    exit 1
  fi
done

mkdir "$tmp/bin"
cat > "$tmp/bin/curl" <<'MOCK'
#!/usr/bin/env bash
case "${!#}" in
  */runs/42) cat "$MOCK_DIR/run.json" ;;
  */runs/42/jobs*) cat "$MOCK_DIR/jobs.json" ;;
  *) exit 22 ;;
esac
MOCK
chmod +x "$tmp/bin/curl"

reset() {
  jq -n --arg sha "$sha" '{id: 42, run_attempt: 1, status: "completed", conclusion: "success",
    repository: {full_name: "phanthienquoc/blue-xchange"}, head_repository: {full_name: "phanthienquoc/blue-xchange"},
    path: ".github/workflows/wf-03-blue-production-deploy.yml", event: "workflow_dispatch",
    head_branch: "master", head_sha: $sha}' > "$tmp/run.json"
  jq -n '{jobs: [{name: "Build, publish and request promotion", conclusion: "success", steps: [
    "Require master", "Build image (native ARM64)", "Run tests inside the release image",
    "Publish the tested image, or reuse an existing release tag",
    "Verify registry digest and ARM64 platform", "Request platform-infra promotion"
    | {name: ., conclusion: "success"}]}]}' > "$tmp/jobs.json"
}
verify() {
  env PATH="$tmp/bin:$PATH" MOCK_DIR="$tmp" SOURCE_RUN_ID=42 SOURCE_RUN_ATTEMPT=1 SOURCE_HEAD_SHA="$sha" \
    BLUE_PROVENANCE_MAX_ATTEMPTS=1 BLUE_PROVENANCE_RETRY_DELAY_SECONDS=0 \
    bash "$root/scripts/verify-blue-publisher-run.sh" >/dev/null 2>&1
}
reset
verify
for spec in \
  'run|.head_branch = "feature"' 'run|.conclusion = "failure"' 'run|.status = "in_progress"' \
  'run|.event = "push"' 'run|.run_attempt = 2' 'run|.head_sha = ("b" * 40)' \
  'run|.head_repository.full_name = "fork/blue-xchange"' 'run|.path = "other.yml"' \
  'jobs|.jobs = []' 'jobs|.jobs += .jobs' 'jobs|.jobs[0].steps[2].conclusion = "skipped"'; do
  reset
  file="$tmp/${spec%%|*}.json"
  jq "${spec#*|}" "$file" > "$tmp/new" && mv "$tmp/new" "$file"
  if verify; then
    echo "Expected Blue provenance rejection: $spec" >&2
    exit 1
  fi
done
echo "Blue release receiver tests passed."
