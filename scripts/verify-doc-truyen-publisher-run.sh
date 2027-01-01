#!/usr/bin/env bash
# Proves that the dispatch came from a successful WF-03 run on doc-truyen master.
# The payload schema is checked first by verify-doc-truyen-dispatch-payload.sh.
set -euo pipefail

: "${SOURCE_RUN_ID:?}" "${SOURCE_RUN_ATTEMPT:?}" "${SOURCE_HEAD_SHA:?}"
MAX_ATTEMPTS="${DOC_TRUYEN_PROVENANCE_MAX_ATTEMPTS:-24}"
RETRY_DELAY_SECONDS="${DOC_TRUYEN_PROVENANCE_RETRY_DELAY_SECONDS:-5}"

# doc-truyen is private, so its Actions API needs a credential. It is only ever sent to api_url.
DOC_TRUYEN_SOURCE_READ_TOKEN="${DOC_TRUYEN_SOURCE_READ_TOKEN:-}"

fail() {
  echo "::error::$*" >&2
  exit 1
}
[[ -n "$DOC_TRUYEN_SOURCE_READ_TOKEN" ]] || fail "DOC_TRUYEN_SOURCE_READ_TOKEN is required to read the private Doc Truyen source run."
[[ "$SOURCE_RUN_ID" =~ ^[1-9][0-9]*$ ]] || fail "Doc Truyen source run ID must be a positive integer."

api_url="https://api.github.com/repos/phanthienquoc/doc-truyen/actions/runs/$SOURCE_RUN_ID"
api_get() {
  curl --fail --silent --show-error --connect-timeout 5 --max-time 15 \
    -H "Accept: application/vnd.github+json" -H "X-GitHub-Api-Version: 2022-11-28" \
    -H "Authorization: Bearer $DOC_TRUYEN_SOURCE_READ_TOKEN" "$1"
}

run=""
for attempt in $(seq 1 "$MAX_ATTEMPTS"); do
  if run="$(api_get "$api_url")" && [[ "$(jq -r '.status' <<< "$run")" == "completed" ]]; then
    break
  fi
  run=""
  echo "Waiting for Doc Truyen publisher run #$SOURCE_RUN_ID to complete (attempt $attempt/$MAX_ATTEMPTS)."
  sleep "$RETRY_DELAY_SECONDS"
done
[[ -n "$run" ]] || fail "Doc Truyen publisher run #$SOURCE_RUN_ID did not complete within the verification window, or the token cannot read Actions on doc-truyen."

jq -e --arg id "$SOURCE_RUN_ID" --arg attempt "$SOURCE_RUN_ATTEMPT" --arg sha "$SOURCE_HEAD_SHA" '
  (.id | tostring) == $id
  and (.run_attempt | tostring) == $attempt
  and .repository.full_name == "phanthienquoc/doc-truyen"
  and .head_repository.full_name == "phanthienquoc/doc-truyen"
  and .path == ".github/workflows/wf-03-doc-truyen-production-deploy.yml"
  and .event == "workflow_dispatch"
  and .head_branch == "master"
  and .head_sha == $sha
  and .conclusion == "success"
' <<< "$run" >/dev/null || fail "Doc Truyen publisher run #$SOURCE_RUN_ID does not match the dispatch payload or did not succeed."

jobs="$(api_get "$api_url/jobs?per_page=100")" || fail "Unable to fetch Doc Truyen publisher job evidence."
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
' <<< "$jobs" >/dev/null || fail "Doc Truyen publisher run #$SOURCE_RUN_ID is missing a required successful release step."

echo "Verified Doc Truyen publisher run #$SOURCE_RUN_ID (attempt $SOURCE_RUN_ATTEMPT, sha $SOURCE_HEAD_SHA)."
