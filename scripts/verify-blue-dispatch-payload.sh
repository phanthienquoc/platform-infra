#!/usr/bin/env bash
set -euo pipefail

EVENT_FILE="${1:-${GITHUB_EVENT_PATH:-}}"
[[ -n "$EVENT_FILE" && -f "$EVENT_FILE" ]] || {
  echo "::error::GitHub Blue repository-dispatch event file is unavailable." >&2
  exit 1
}

jq -e '
  (.client_payload // null) as $p
  | .action == "blue-release-requested"
    and ($p | type == "object")
    and ($p | keys == ["app", "release", "source_event", "source_head_sha", "source_run_attempt", "source_run_id", "source_workflow_path", "worker_digest"])
    and ([$p[] | type == "string"] | all)
    and $p.app == "blue-xchange"
    and ($p.release | test("^prod-v[0-9]+\\.[0-9]+\\.[0-9]+-[0-9a-f]{40}$"))
    and ($p.worker_digest | test("^sha256:[0-9a-f]{64}$"))
    and ($p.source_run_id | test("^[1-9][0-9]*$"))
    and ($p.source_run_attempt | test("^[1-9][0-9]*$"))
    and $p.source_workflow_path == ".github/workflows/wf-03-blue-production-deploy.yml"
    and $p.source_event == "workflow_dispatch"
    and ($p.source_head_sha | test("^[0-9a-f]{40}$"))
    and ($p.release | endswith("-" + $p.source_head_sha))
' "$EVENT_FILE" >/dev/null || {
  echo "::error::Blue repository-dispatch client_payload does not match the exact approved schema." >&2
  exit 1
}
echo "Verified exact Blue repository-dispatch client_payload schema."
