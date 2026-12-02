#!/usr/bin/env bash
# Production image guard: preserve immutable image replacement protection.
# Only match actual container image fields; ignore image strings inside annotations such as last-applied-configuration.
set -euo pipefail

MODE="${1:-check}"
ROOT="${GITHUB_WORKSPACE:-$(pwd)}"
cd "$ROOT"


extract_removed_image_lines() {
  grep -E '^-[[:space:]]+image:[[:space:]]+' || true
}

# Treat a TCE tag -> digest diff as representation-only only when every pod
# still using that exact tag reports the desired immutable digest as imageID.
# Missing pod evidence, a different digest, or any other repository fails closed.
verified_tce_tag_digest_equivalence() {
  local live_image="$1" desired_image="$2" pods_json="$3"
  local repository digest

  case "$live_image" in
    ghcr.io/phanthienquoc/tce-dashboard/web:prod-v*)
      repository="ghcr.io/phanthienquoc/tce-dashboard/web"
      ;;
    ghcr.io/phanthienquoc/tce-dashboard/service:prod-v*)
      repository="ghcr.io/phanthienquoc/tce-dashboard/service"
      ;;
    *)
      return 1
      ;;
  esac

  [[ "$desired_image" == "$repository@sha256:"* ]] || return 1
  digest="${desired_image##*@}"
  [[ "$digest" =~ ^sha256:[a-f0-9]{64}$ ]] || return 1

  jq -e --arg live_image "$live_image" --arg digest "$digest" '
    [
      .items[]? as $pod
      | ((($pod.spec.containers // []) + ($pod.spec.initContainers // []))[]?)
      | select(.image == $live_image)
      | . as $container
      | {
          image_id: ([
            ((($pod.status.containerStatuses // []) + ($pod.status.initContainerStatuses // []))[]?)
            | select(.name == $container.name)
            | (.imageID // "")
          ][0] // "")
        }
    ] as $matches
    | ($matches | length) > 0
      and all($matches[]; (.image_id | length) > 0 and (.image_id | endswith($digest)))
  ' <<< "$pods_json" >/dev/null
}

self_test() {
  local fixture removed_images actual_count live_image desired_image pods_json

  fixture="$(cat <<'EOF'
-        image: ghcr.io/example/app:old
-            image: ghcr.io/example/init:old
-        {"last-applied-configuration":"image: ghcr.io/example/app:old"}
+        image: ghcr.io/example/app@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
EOF
)"
  removed_images="$(printf "%s\n" "$fixture" | extract_removed_image_lines)"
  actual_count="$(printf "%s\n" "$removed_images" | grep -c '^-' || true)"
  [[ "$actual_count" -eq 2 ]] || {
    echo "Expected two removed YAML image fields, detected $actual_count." >&2
    return 1
  }
  if grep -q 'last-applied-configuration' <<<"$removed_images"; then
    echo "The image guard must ignore serialized annotations." >&2
    return 1
  fi

  live_image="ghcr.io/phanthienquoc/tce-dashboard/web:prod-v0.1.0-test"
  desired_image="ghcr.io/phanthienquoc/tce-dashboard/web@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
  pods_json="$(cat <<'EOF'
{"items":[{"spec":{"containers":[{"name":"frontend","image":"ghcr.io/phanthienquoc/tce-dashboard/web:prod-v0.1.0-test"}]},"status":{"containerStatuses":[{"name":"frontend","imageID":"ghcr.io/phanthienquoc/tce-dashboard/web@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}]}}]}
EOF
)"
  verified_tce_tag_digest_equivalence "$live_image" "$desired_image" "$pods_json" || {
    echo "Expected an exact live TCE imageID/digest match to pass." >&2
    return 1
  }
  if verified_tce_tag_digest_equivalence "$live_image" "ghcr.io/phanthienquoc/tce-dashboard/web@sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb" "$pods_json"; then
    echo "A different live TCE digest must fail closed." >&2
    return 1
  fi
  if verified_tce_tag_digest_equivalence "$live_image" "$desired_image" '{"items":[]}'; then
    echo "Missing live TCE pod evidence must fail closed." >&2
    return 1
  fi
  if verified_tce_tag_digest_equivalence "$live_image" "ghcr.io/phanthienquoc/tce-dashboard/service@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" "$pods_json"; then
    echo "A repository mismatch must fail closed." >&2
    return 1
  fi

  echo "Reconcile image guard parser and live-digest equivalence tests passed."
}

case "$MODE" in
  check)
    ;;
  --self-test)
    self_test
    exit 0
    ;;
  *)
    echo "Usage: $0 check | --self-test" >&2
    exit 2
    ;;
esac

CERT_MANAGER_MANIFEST_FILE="$ROOT/platform/cert-manager/cert-manager.yaml"
CERT_MANAGER_MANIFEST_PREPARED=false
diff_output=""
cleanup() {
  if [[ "$CERT_MANAGER_MANIFEST_PREPARED" == true ]]; then
    rm -f "$CERT_MANAGER_MANIFEST_FILE"
  fi
  [[ -z "$diff_output" ]] || rm -f "$diff_output"
}
trap cleanup EXIT
bash scripts/prepare-cert-manager-manifest.sh "$CERT_MANAGER_MANIFEST_FILE"
CERT_MANAGER_MANIFEST_PREPARED=true

diff_output="$(mktemp)"

set +e
sudo /usr/local/sbin/platform-kubectl diff -k environments/prod | tee "$diff_output" >/dev/null
rc=$?
set -e

if [[ "$rc" -gt 1 ]]; then
  echo "Kubernetes diff failed with exit code $rc." >&2
  exit "$rc"
fi

if [[ "$rc" -eq 0 ]]; then
  echo "No Kubernetes drift detected; image safety gate is clean."
  exit 0
fi

removed_images="$(extract_removed_image_lines < "$diff_output")"

if [[ -n "$removed_images" ]]; then
  tce_pods_json=""

  while IFS= read -r removed_line; do
    [[ -n "$removed_line" ]] || continue
    old_image="$(sed -E 's/^-+[[:space:]]+image:[[:space:]]+//' <<< "$removed_line")"

    case "$old_image" in
      ghcr.io/phanthienquoc/tce-dashboard/web:prod-v*|ghcr.io/phanthienquoc/tce-dashboard/service:prod-v*)
        case "$old_image" in
          ghcr.io/phanthienquoc/tce-dashboard/web:prod-v*)
            tce_repository="ghcr.io/phanthienquoc/tce-dashboard/web"
            ;;
          ghcr.io/phanthienquoc/tce-dashboard/service:prod-v*)
            tce_repository="ghcr.io/phanthienquoc/tce-dashboard/service"
            ;;
        esac

        desired_tce_image="$(kubectl kustomize environments/prod 2>/dev/null | awk -v repository="$tce_repository" '$1 == "image:" && index($2, repository "@sha256:") == 1 { print $2; exit }')"
        if [[ -z "$tce_pods_json" ]]; then
          tce_pods_json="$(sudo /usr/local/sbin/platform-kubectl get pods -n tce-prod -o json)"
        fi

        if verified_tce_tag_digest_equivalence "$old_image" "$desired_tce_image" "$tce_pods_json"; then
          echo "Allowing TCE tag -> digest normalization: every pod using $old_image reports the desired immutable digest."
          continue
        fi
        ;;
      rancher/kubectl:v1.36.3)
        desired_debug_image="$(kubectl kustomize environments/prod 2>/dev/null | grep -F -- 'image: rancher/kubectl:v1.36.2' || true)"
        if [[ -n "$desired_debug_image" ]]; then
          echo "Allowing the intentional k3s-debug collector image update v1.36.3 -> v1.36.2."
          continue
        fi
        ;;
    esac

    echo "ERROR: reconciliation would replace an existing workload image." >&2
    echo "The scheduled reconciler refuses image changes to prevent an unintended rollback." >&2
    echo "Removed image reference: $old_image" >&2
    echo "Promote the intended immutable image through GitOps, or use the explicit manual override for a deliberate image change." >&2
    exit 10
  done <<< "$removed_images"
fi

echo "Kubernetes drift detected, but no existing workload image replacement was found."
