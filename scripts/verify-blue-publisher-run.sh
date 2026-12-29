#!/usr/bin/env bash
# Proves that the dispatch came from a successful WF-03 run on blue-xchange master.
# The payload schema is checked first by verify-blue-dispatch-payload.sh.
set -euo pipefail

: "${SOURCE_RUN_ID:?}" "${SOURCE_RUN_ATTEMPT:?}" "${SOURCE_HEAD_SHA:?}"
MAX_ATTEMPTS="${BLUE_PROVENANCE_MAX_ATTEMPTS:-24}"
RETRY_DELAY_SECONDS="${BLUE_PROVENANCE_RETRY_DELAY_SECONDS:-5}"

fail() {
  echo "::error::$*" >&2
  exit 1
}
[[ "$SOURCE_RUN_ID" =~ ^[1-9][0-9]*$ ]] || fail "Blue source run ID must be a positive integer."

api_url="https://api.github.com/repos/phanthienquoc/blue-xchange/actions/runs/$SOURCE_RUN_ID"
api_get() {
  curl --fail --silent --show-error --connect-timeout 5 --max-time 15 \
    -H "Accept: application/vnd.github+json" -H "X-GitHub-Api-Version: 2022-11-28" "$1"
}

run=""
for attempt in $(seq 1 "$MAX_ATTEMPTS"); do
  if run="$(api_get "$api_url")" && [[ "$(jq -r '.status' <<< "$run")" == "completed" ]]; then
    break
  fi
  run=""
  echo "Waiting for Blue publisher run #$SOURCE_RUN_ID to complete (attempt $attempt/$MAX_ATTEMPTS)."
  sleep "$RETRY_DELAY_SECONDS"
done
[[ -n "$run" ]] || fail "Blue publisher run #$SOURCE_RUN_ID did not complete within the verification window."

jq -e --arg id "$SOURCE_RUN_ID" --arg attempt "$SOURCE_RUN_ATTEMPT" --arg sha "$SOURCE_HEAD_SHA" '
  (.id | tostring) == $id
  and (.run_attempt | tostring) == $attempt
  and .repository.full_name == "phanthienquoc/blue-xchange"
  and .head_repository.full_name == "phanthienquoc/blue-xchange"
  and .path == ".github/workflows/wf-03-blue-production-deploy.yml"
  and .event == "workflow_dispatch"
  and .head_branch == "master"
  and .head_sha == $sha
  and .conclusion == "success"
' <<< "$run" >/dev/null || fail "Blue publisher run #$SOURCE_RUN_ID does not match the dispatch payload or did not succeed."

jobs="$(api_get "$api_url/jobs?per_page=100")" || fail "Unable to fetch Blue publisher job evidence."
jq -e '
  [.jobs[] | select(.name == "Build, publish and request promotion")] as $jobs
  | ($jobs | length) == 1
    and $jobs[0].conclusion == "success"
    and (["Require master",
          "Build image (native ARM64)",
          "Run tests inside the release image",
          "Publish the tested image, or reuse an existing release tag",
          "Verify registry digest and ARM64 platform",
          "Request platform-infra promotion"]
         | all(. as $name | [$jobs[0].steps[] | select(.name == $name and .conclusion == "success")] | length == 1))
' <<< "$jobs" >/dev/null || fail "Blue publisher run #$SOURCE_RUN_ID is missing a required successful release step."

echo "Verified Blue publisher run #$SOURCE_RUN_ID (attempt $SOURCE_RUN_ATTEMPT, sha $SOURCE_HEAD_SHA)."
