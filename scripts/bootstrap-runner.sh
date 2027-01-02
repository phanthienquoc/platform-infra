#!/usr/bin/env bash
set -euo pipefail
REPO_URL="${REPO_URL:-https://github.com/phanthienquoc/platform-infra}"
RUNNER_NAME="${RUNNER_NAME:-platform-k3s-01}"
RUNNER_USER="${RUNNER_USER:-github-runner}"
RUNNER_DIR="${RUNNER_DIR:-/opt/actions-runner}"
LABELS="${RUNNER_LABELS:-self-hosted,linux,arm64,platform-infra,k3s,vps}"
: "${RUNNER_TOKEN:?Set RUNNER_TOKEN to the short-lived GitHub runner registration token}"
if [[ "$(id -u)" -ne 0 ]]; then echo "Run with sudo -E bash $0"; exit 1; fi
if [[ "$(uname -m)" != "aarch64" ]]; then echo "This bootstrap expects ARM64/aarch64."; exit 1; fi
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y curl jq tar ca-certificates libicu70 libssl3 libkrb5-3 zlib1g
id -u "$RUNNER_USER" >/dev/null 2>&1 || useradd --create-home --shell /bin/bash "$RUNNER_USER"
usermod -aG docker "$RUNNER_USER" 2>/dev/null || true
install -d -o "$RUNNER_USER" -g "$RUNNER_USER" "$RUNNER_DIR"
DOWNLOAD_URL="$(curl -fsSL https://api.github.com/repos/actions/runner/releases/latest | jq -r '.assets[] | select(.name | test("actions-runner-linux-arm64-.*\\.tar\\.gz$")) | .browser_download_url' | head -1)"
[[ -n "$DOWNLOAD_URL" ]] || { echo "Unable to resolve ARM64 runner download URL."; exit 1; }
if [[ ! -f "$RUNNER_DIR/.runner" ]]; then
  rm -rf "${RUNNER_DIR:?}"/*
  tmp="$(mktemp)"
  trap 'rm -f "$tmp"' EXIT
  curl -fsSL "$DOWNLOAD_URL" -o "$tmp"
  tar -xzf "$tmp" -C "$RUNNER_DIR"
  chown -R "$RUNNER_USER:$RUNNER_USER" "$RUNNER_DIR"
  sudo -u "$RUNNER_USER" "$RUNNER_DIR/config.sh" --unattended --url "$REPO_URL" --token "$RUNNER_TOKEN" --name "$RUNNER_NAME" --labels "$LABELS" --work "_work" --replace
fi
cat >/usr/local/sbin/platform-kubectl <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

KUBECTL=(/usr/local/bin/k3s kubectl)

namespace_storage_snapshot_refs() {
  [[ "$#" -eq 1 ]] || {
    echo "platform-kubectl: namespace_storage_snapshot_refs requires exactly one namespace" >&2
    return 2
  }
  local namespace="$1" namespaced_resources cluster_resources resource objects content_json
  case "$namespace" in
    stock-prod|media-prod) ;;
    *)
      echo "platform-kubectl: snapshot inventory is restricted to the two retired namespaces" >&2
      return 2
      ;;
  esac

  namespaced_resources="$("${KUBECTL[@]}" api-resources --api-group=snapshot.storage.k8s.io --verbs=list --namespaced -o name)"
  while IFS= read -r resource; do
    [[ "$resource" == "volumesnapshots.snapshot.storage.k8s.io" ]] || continue
    objects="$("${KUBECTL[@]}" get "$resource" -n "$namespace" -o name)"
    [[ -z "$objects" ]] || printf '%s\n' "$objects"
  done <<< "$namespaced_resources"

  cluster_resources="$("${KUBECTL[@]}" api-resources --api-group=snapshot.storage.k8s.io --verbs=list --namespaced=false -o name)"
  while IFS= read -r resource; do
    [[ "$resource" == "volumesnapshotcontents.snapshot.storage.k8s.io" ]] || continue
    content_json="$("${KUBECTL[@]}" get "$resource" -o json)"
    jq -r --arg namespace "$namespace" '
      .items[]?
      | select(.spec.volumeSnapshotRef.namespace == $namespace)
      | "volumesnapshotcontent.snapshot.storage.k8s.io/\(.metadata.name)"
    ' <<< "$content_json"
  done <<< "$cluster_resources"
}

case "${1:-}" in
  version)
    [[ "$#" -eq 1 ]] || exit 2
    exec "${KUBECTL[@]}" version --client
    ;;
  get)
    shift
    case "${1:-}" in
      all|nodes|namespace|namespaces|ns|pods|po|deployments|deployment|deploy|statefulsets|services|svc|ingress|ingresses|certificates|certificate|cert|jobs|cronjobs|pv|pvc|storageclasses)
        exec "${KUBECTL[@]}" get "$@"
        ;;
    esac
    ;;
  policy-version)
    [[ "$#" -eq 1 ]] || exit 2
    echo "platform-kubectl policy: rollout-status-v18-doc-truyen"
    exit 0
    ;;
  reconcile-ghcr-pull)
    [[ "$#" -eq 1 ]] || {
      echo "platform-kubectl: reconcile-ghcr-pull takes no arguments" >&2
      exit 2
    }
    IFS= read -r ghcr_username || true
    IFS= read -r ghcr_token || true
    [[ -n "$ghcr_username" && -n "$ghcr_token" ]] || {
      echo "platform-kubectl: GHCR credentials must be provided on stdin" >&2
      exit 2
    }
    # Single platform-owned pull credential for all production GHCR workloads.
    # Keep this allowlist aligned with the private-image production namespaces.
    ghcr_namespaces=(microfe-platform tce-prod blue-prod doc-truyen-prod)
    for namespace in "${ghcr_namespaces[@]}"; do
      if ! "${KUBECTL[@]}" get namespace "$namespace" >/dev/null 2>&1; then
        echo "Skipping GHCR setup for absent namespace: $namespace"
        continue
      fi

      "${KUBECTL[@]}" -n "$namespace" create secret docker-registry ghcr-pull \
        --docker-server=ghcr.io \
        --docker-username="$ghcr_username" \
        --docker-password="$ghcr_token" \
        --dry-run=client -o yaml | "${KUBECTL[@]}" apply -f -
      "${KUBECTL[@]}" -n "$namespace" patch serviceaccount default \
        --type="merge" \
        -p '{"imagePullSecrets":[{"name":"ghcr-pull"}]}'

      # Normalize existing per-Deployment overrides to the platform-owned secret.
      deployment_names="$("${KUBECTL[@]}" -n "$namespace" get deployments -o json | jq -r '
        .items[]
        | select([.spec.template.spec.containers[]?, .spec.template.spec.initContainers[]?]
          | any((.image // "") | startswith("ghcr.io/")))
        | .metadata.name
      ')"
      while IFS= read -r deployment; do
        [[ -n "$deployment" ]] || continue
        "${KUBECTL[@]}" -n "$namespace" patch deployment "$deployment" \
          --type="merge" \
          -p '{"spec":{"template":{"spec":{"imagePullSecrets":[{"name":"ghcr-pull"}]}}}}'
      done <<< "$deployment_names"
    done
    exit 0
    ;;
  inventory-namespace)
    [[ "$#" -eq 2 ]] || {
      echo "platform-kubectl: inventory-namespace requires exactly one namespace" >&2
      exit 2
    }
    namespace="$2"
    case "$namespace" in
      stock-prod|media-prod) ;;
      *)
        echo "platform-kubectl: inventory-namespace is restricted to the two retired namespaces" >&2
        exit 2
        ;;
    esac
    "${KUBECTL[@]}" get namespace "$namespace" >/dev/null
    resources="$("${KUBECTL[@]}" api-resources --verbs=list --namespaced -o name)"
    while IFS= read -r resource; do
      [[ -n "$resource" ]] || continue
      [[ "$resource" == "volumesnapshots.snapshot.storage.k8s.io" ]] && continue
      objects="$("${KUBECTL[@]}" get "$resource" -n "$namespace" -o name)"
      if [[ -n "$objects" ]]; then
        printf "%s\n" "$objects"
      fi
    done <<< "$resources"
    namespace_storage_snapshot_refs "$namespace"
    exit 0
    ;;
  decommission-stock-media)
    [[ "$#" -eq 1 ]] || {
      echo "platform-kubectl: decommission-stock-media takes no arguments; confirmations must be provided on stdin" >&2
      exit 2
    }
    IFS= read -r confirmation || true
    IFS= read -r data_review || true
    IFS= read -r dns_review || true
    IFS= read -r runner_retirement || true
    [[ "$confirmation" == "DELETE-STOCK-PROD-AND-MEDIA-PROD" &&
       "$data_review" == "BACKUP-AND-EXTERNAL-DATA-REVIEWED" &&
       "$dns_review" == "AUTHORITATIVE-DNS-OWNERSHIP-REVIEWED" &&
       "$runner_retirement" == "MEDIA-RUNNER-DISABLED-STOPPED-AND-UNREGISTERED" ]] || {
      echo "platform-kubectl: namespace, backup/external-data, DNS ownership, or Media runner retirement confirmation failed; no namespace was changed" >&2
      exit 2
    }
    for namespace in stock-prod media-prod; do
      "${KUBECTL[@]}" get namespace "$namespace" >/dev/null
      pvc_json="$("${KUBECTL[@]}" get pvc -n "$namespace" -o json)"
      pvc_count="$(jq -r '.items | length' <<< "$pvc_json")"
      [[ "$pvc_count" == "0" ]] || {
        echo "platform-kubectl: PVCs remain in $namespace; aborting namespace deletion" >&2
        exit 1
      }
      pv_claims="$("${KUBECTL[@]}" get pv -o json | jq -r --arg namespace "$namespace" '.items[]? | select(.spec.claimRef.namespace == $namespace) | .metadata.name')"
      [[ -z "$pv_claims" ]] || {
        echo "platform-kubectl: PV claims remain for $namespace; aborting namespace deletion" >&2
        printf '%s\n' "$pv_claims" >&2
        exit 1
      }

      snapshot_refs="$(namespace_storage_snapshot_refs "$namespace")"
      [[ -z "$snapshot_refs" ]] || {
        echo "platform-kubectl: VolumeSnapshot references remain for $namespace; aborting namespace deletion" >&2
        printf '%s\n' "$snapshot_refs" >&2
        exit 1
      }
    done
    "${KUBECTL[@]}" delete namespace stock-prod media-prod --wait=true --timeout=300s
    for namespace in stock-prod media-prod; do
      if "${KUBECTL[@]}" get namespace "$namespace" >/dev/null 2>&1; then
        echo "platform-kubectl: namespace $namespace still exists after deletion" >&2
        exit 1
      fi
    done
    "${KUBECTL[@]}" get namespace tce-prod >/dev/null
    "${KUBECTL[@]}" get namespace microfe-platform >/dev/null
    echo "Retired workload namespaces are absent; active TCE and MicroFE namespaces remain."
    exit 0
    ;;
  provision-auth-secret)
    [[ "$#" -eq 1 ]] || {
      echo "platform-kubectl: provision-auth-secret takes no arguments; values must be provided on stdin" >&2
      exit 2
    }
    # Read four newline-delimited values from stdin. Never echo them or enable shell tracing.
    IFS= read -r supabase_url || true
    IFS= read -r supabase_service_role_key || true
    IFS= read -r jwt_secret || true
    IFS= read -r mfa_encryption_key || true
    [[ -n "$supabase_url" && -n "$supabase_service_role_key" && -n "$jwt_secret" && -n "$mfa_encryption_key" ]] || {
      unset supabase_url supabase_service_role_key jwt_secret mfa_encryption_key
      echo "platform-kubectl: all four Auth runtime values are required; values suppressed" >&2
      exit 2
    }
    [[ "$supabase_url" == https://* ]] || {
      unset supabase_url supabase_service_role_key jwt_secret mfa_encryption_key
      echo "platform-kubectl: SUPABASE_URL must use HTTPS; values suppressed" >&2
      exit 2
    }
    [[ "${#jwt_secret}" -ge 32 ]] || {
      unset supabase_url supabase_service_role_key jwt_secret mfa_encryption_key
      echo "platform-kubectl: JWT_SECRET must contain at least 32 characters; values suppressed" >&2
      exit 2
    }
    # Values flow only through stdin and a pipe; no command-line args, temp files, output, or logs.
    if ! {
      printf 'SUPABASE_URL=%s\n' "$supabase_url"
      printf 'SUPABASE_SERVICE_ROLE_KEY=%s\n' "$supabase_service_role_key"
      printf 'JWT_SECRET=%s\n' "$jwt_secret"
      printf 'MFA_ENCRYPTION_KEY=%s\n' "$mfa_encryption_key"
    } | "${KUBECTL[@]}" -n microfe-platform create secret generic microfe-auth-secrets --from-env-file=/dev/stdin --dry-run=client -o yaml | "${KUBECTL[@]}" apply -f - >/dev/null; then
      unset supabase_url supabase_service_role_key jwt_secret mfa_encryption_key
      echo "platform-kubectl: failed to provision Auth runtime Secret; values suppressed" >&2
      exit 1
    fi
    unset supabase_url supabase_service_role_key jwt_secret mfa_encryption_key
    echo "Auth runtime Secret provisioned in microfe-platform; values suppressed."
    exit 0
    ;;
  verify-auth-secret)
    [[ "$#" -eq 1 ]] || {
      echo "platform-kubectl: verify-auth-secret takes no arguments" >&2
      exit 2
    }

    secret_json="$("${KUBECTL[@]}" -n microfe-platform get secret microfe-auth-secrets -o json 2>/dev/null)" || {
      echo "platform-kubectl: missing microfe-auth-secrets in namespace microfe-platform; run the protected platform-infra production provisioning workflow" >&2
      exit 1
    }
    for key in SUPABASE_URL SUPABASE_SERVICE_ROLE_KEY JWT_SECRET MFA_ENCRYPTION_KEY; do
      printf '%s' "$secret_json" | jq -e --arg key "$key" '.data[$key] != null and .data[$key] != ""' >/dev/null || {
        echo "platform-kubectl: microfe-auth-secrets is missing required key: $key" >&2
        exit 1
      }
    done
    unset secret_json
    echo "Auth runtime Secret exists and contains all required keys; values suppressed."
    exit 0
    ;;
  provision-doc-truyen-secret)
    [[ "$#" -eq 1 ]] || {
      echo "platform-kubectl: provision-doc-truyen-secret takes no arguments; values must be provided on stdin" >&2
      exit 2
    }
    # Read two newline-delimited values from stdin. Never echo them or enable shell tracing.
    # An empty value keeps what the cluster already has. Without any worker token, generate one.
    IFS= read -r worker_token || true
    IFS= read -r mongo_url || true
    existing="$("${KUBECTL[@]}" -n doc-truyen-prod get secret doc-truyen-secrets --ignore-not-found -o json)" || {
      unset worker_token mongo_url existing
      echo "platform-kubectl: cannot read the current Doc Truyen Secret; nothing was changed" >&2
      exit 1
    }
    if [[ -n "$existing" ]]; then
      [[ -n "$worker_token" ]] || worker_token="$(jq -r '.data.WORKER_TOKEN // "" | @base64d' <<< "$existing")"
      [[ -n "$mongo_url" ]] || mongo_url="$(jq -r '.data.MONGO_URL // "" | @base64d' <<< "$existing")"
    fi
    unset existing
    [[ -n "$worker_token" ]] || worker_token="$(od -An -N32 -tx1 /dev/urandom | tr -d ' \n')"
    [[ "${#worker_token}" -ge 24 && ( -z "$mongo_url" || "$mongo_url" == mongodb+srv://?*:?*@?* ) ]] || {
      unset worker_token mongo_url
      echo "platform-kubectl: the worker token needs 24+ characters and the Mongo URL must be mongodb+srv:// with credentials; values suppressed" >&2
      exit 2
    }
    if ! {
      printf 'WORKER_TOKEN=%s\n' "$worker_token"
      [[ -z "$mongo_url" ]] || printf 'MONGO_URL=%s\n' "$mongo_url"
    } | "${KUBECTL[@]}" -n doc-truyen-prod create secret generic doc-truyen-secrets --from-env-file=/dev/stdin --dry-run=client -o yaml | "${KUBECTL[@]}" apply -f - >/dev/null; then
      unset worker_token mongo_url
      echo "platform-kubectl: failed to provision the Doc Truyen runtime Secret; values suppressed" >&2
      exit 1
    fi
    unset worker_token mongo_url
    echo "Doc Truyen runtime Secret provisioned in doc-truyen-prod; values suppressed."
    exit 0
    ;;
  provision-keycloak-secret)
    [[ "$#" -eq 1 ]] || {
      echo "platform-kubectl: provision-keycloak-secret takes no arguments; values must be provided on stdin" >&2
      exit 2
    }
    # Read only protected values from stdin. Never echo, trace or put credentials in argv/files.
    IFS= read -r keycloak_db_url || true
    IFS= read -r keycloak_db_username || true
    IFS= read -r keycloak_db_password || true
    IFS= read -r keycloak_admin_username || true
    IFS= read -r keycloak_admin_password || true
    if [[ "$keycloak_db_url" != "jdbc:postgresql://aws-1-ap-southeast-1.pooler.supabase.com:5432/postgres?sslmode=require" ||
          "$keycloak_db_username" != "keycloak_runtime.gtqovpusfyyvxpeezxlo" ||
          "${#keycloak_db_password}" -lt 32 ||
          -z "$keycloak_admin_username" ||
          "${#keycloak_admin_password}" -lt 24 ]]; then
      unset keycloak_db_url keycloak_db_username keycloak_db_password keycloak_admin_username keycloak_admin_password
      echo "platform-kubectl: Keycloak credentials failed validation; values suppressed" >&2
      exit 2
    fi
    if ! {
      printf 'KEYCLOAK_DB_URL=%s\n' "$keycloak_db_url"
      printf 'KEYCLOAK_DB_USERNAME=%s\n' "$keycloak_db_username"
      printf 'KEYCLOAK_DB_PASSWORD=%s\n' "$keycloak_db_password"
      printf 'KEYCLOAK_ADMIN_USERNAME=%s\n' "$keycloak_admin_username"
      printf 'KEYCLOAK_ADMIN_PASSWORD=%s\n' "$keycloak_admin_password"
    } | "${KUBECTL[@]}" -n microfe-platform create secret generic keycloak-runtime-secrets --from-env-file=/dev/stdin --dry-run=client -o yaml | "${KUBECTL[@]}" apply -f - >/dev/null; then
      unset keycloak_db_url keycloak_db_username keycloak_db_password keycloak_admin_username keycloak_admin_password
      echo "platform-kubectl: failed to provision Keycloak runtime Secret; values suppressed" >&2
      exit 1
    fi
    unset keycloak_db_url keycloak_db_username keycloak_db_password keycloak_admin_username keycloak_admin_password
    echo "Keycloak runtime Secret provisioned; values suppressed."
    exit 0
    ;;
  verify-keycloak-secret)
    [[ "$#" -eq 1 ]] || exit 2
    secret_json="$("${KUBECTL[@]}" -n microfe-platform get secret keycloak-runtime-secrets -o json 2>/dev/null)" || {
      echo "platform-kubectl: keycloak-runtime-secrets is missing" >&2
      exit 1
    }
    for key in KEYCLOAK_DB_URL KEYCLOAK_DB_USERNAME KEYCLOAK_DB_PASSWORD KEYCLOAK_ADMIN_USERNAME KEYCLOAK_ADMIN_PASSWORD; do
      printf '%s' "$secret_json" | jq -e --arg key "$key" '.data[$key] != null and .data[$key] != ""' >/dev/null || {
        unset secret_json
        echo "platform-kubectl: keycloak-runtime-secrets is missing required key: $key" >&2
        exit 1
      }
    done
    username="$(printf '%s' "$secret_json" | jq -r '.data.KEYCLOAK_DB_USERNAME | @base64d')"
    url="$(printf '%s' "$secret_json" | jq -r '.data.KEYCLOAK_DB_URL | @base64d')"
    unset secret_json
    [[ "$username" == "keycloak_runtime.gtqovpusfyyvxpeezxlo" && "$url" == "jdbc:postgresql://aws-1-ap-southeast-1.pooler.supabase.com:5432/postgres?sslmode=require" ]] || {
      unset username url
      echo "platform-kubectl: Keycloak runtime Secret has invalid DB target/user; values suppressed" >&2
      exit 1
    }
    unset username url
    echo "Keycloak runtime Secret exists and passed key/target validation; values suppressed."
    exit 0
    ;;
  restart-blocked-image-pulls)
    [[ "$#" -eq 2 ]] || {
      echo "platform-kubectl: restart-blocked-image-pulls requires exactly one application scope" >&2
      exit 2
    }

    restart_if_blocked() {
      local namespace="$1"
      local deployment="$2"
      local selector
      local waiting_failures
      local permanent_failures

      selector="$( "${KUBECTL[@]}" -n "$namespace" get deployment "$deployment" -o json |
        jq -r '.spec.selector.matchLabels // {} | to_entries | map("\(.key)=\(.value)") | join(",")')"
      [[ -n "$selector" ]] || {
        echo "platform-kubectl: deployment $namespace/$deployment has no matchLabels selector" >&2
        return 1
      }

      waiting_failures="$( "${KUBECTL[@]}" -n "$namespace" get pods -l "$selector" -o json |
        jq -c '[.items[]? | ((.status.containerStatuses // []) + (.status.initContainerStatuses // []))[]? |
          select(.state.waiting.reason? == "ImagePullBackOff" or .state.waiting.reason? == "ErrImagePull") |
          {reason: .state.waiting.reason, message: (.state.waiting.message // "")}]')"
      permanent_failures="$(jq -r '[.[] |
        select((.message | ascii_downcase) | test("no match for platform in manifest|manifest unknown|manifest not found")) |
        "\(.reason): \(.message)"] | unique | join("; ")' <<< "$waiting_failures")"

      if [[ -n "$permanent_failures" ]]; then
        echo "Permanent image-pull failure for $namespace/$deployment; skipping rollout restart: $permanent_failures"
      elif [[ "$waiting_failures" != "[]" ]]; then
        echo "Transient image-pull failure detected for $namespace/$deployment; restarting only that deployment."
        "${KUBECTL[@]}" -n "$namespace" rollout restart "deployment/$deployment"
      else
        echo "No image-pull failures for $namespace/$deployment."
      fi
    }

    # Blue is onboarded in stages: its Deployment may legitimately not exist yet.
    restart_blue_if_blocked() {
      local existing
      existing="$("${KUBECTL[@]}" -n blue-prod get deployment blue-worker --ignore-not-found -o name)"
      if [[ -z "$existing" ]]; then
        echo "Blue worker is not deployed; nothing to restart."
        return 0
      fi
      restart_if_blocked blue-prod blue-worker
    }

    # Doc Truyen is onboarded in stages too.
    restart_doc_truyen_if_blocked() {
      local deployment existing
      for deployment in nghe tai-chu; do
        existing="$("${KUBECTL[@]}" -n doc-truyen-prod get deployment "$deployment" --ignore-not-found -o name)"
        if [[ -z "$existing" ]]; then
          echo "doc-truyen-prod/$deployment is not deployed; nothing to restart."
          continue
        fi
        restart_if_blocked doc-truyen-prod "$deployment"
      done
    }

    case "$2" in
      microfe)
        restart_if_blocked microfe-platform microfe-shell
        restart_if_blocked microfe-platform microfe-ws
        ;;
      auth-service)
        restart_if_blocked microfe-platform microfe-auth
        ;;
      tce-dashboard)
        restart_if_blocked tce-prod tce-service
        restart_if_blocked tce-prod tce-frontend
        ;;
      blue-xchange)
        restart_blue_if_blocked
        ;;
      doc-truyen)
        restart_doc_truyen_if_blocked
        ;;
      all)
        restart_if_blocked microfe-platform microfe-auth
        restart_if_blocked microfe-platform microfe-shell
        restart_if_blocked microfe-platform microfe-ws
        restart_if_blocked tce-prod tce-service
        restart_if_blocked tce-prod tce-frontend
        restart_blue_if_blocked
        restart_doc_truyen_if_blocked
        ;;
      *)
        echo "platform-kubectl: unsupported image-pull restart scope '$2'" >&2
        exit 2
        ;;
    esac
    exit 0
    ;;
  logs)
    # Read-only Keycloak diagnostics: allow a bounded tail only; never permit env/secret reads.
    if [[ "${2:-}" == "deployment/keycloak" && "${3:-}" == "-n" && "${4:-}" == "microfe-platform" && "${5:-}" == "--since=2h" && "${6:-}" == "--tail=200" && "${7:-}" == "" ]]; then
      exec "${KUBECTL[@]}" logs deployment/keycloak -n microfe-platform --since=2h --tail=200
    fi
    echo "platform-kubectl: logs are not allowed by the production wrapper" >&2
    exit 2
    ;;

  apply)
    if [[ "${2:-}" == "-f" && "${4:-}" == "" ]]; then
      case "${3:-}" in
        platform/microfe/namespace.yaml|apps/tce-dashboard/base/namespace.yaml)
          exec "${KUBECTL[@]}" apply -f "${3}"
          ;;
      esac
    fi
    if [[ "${2:-}" == "-k" && "${3:-}" == "platform/keycloak" && "${4:-}" == "" ]]; then
      exec "${KUBECTL[@]}" apply -k platform/keycloak
    fi
    [[ "${2:-}" == "-k" && "${3:-}" == "environments/prod" && "${4:-}" == "" ]] || {
      echo "platform-kubectl: only approved GitOps namespace manifests, -k environments/prod, or -k platform/keycloak are allowed for apply" >&2
      exit 2
    }
    exec "${KUBECTL[@]}" apply -k environments/prod
    ;;
  diff)
    [[ "${2:-}" == "-k" && "${3:-}" == "environments/prod" && "${4:-}" == "" ]] || {
      echo "platform-kubectl: only -k environments/prod is allowed for diff" >&2
      exit 2
    }
    exec "${KUBECTL[@]}" diff -k environments/prod
    ;;
  port-forward)
    [[ "${2:-}" == "-n" && "${3:-}" == "microfe-platform" && "${4:-}" == "svc/microfe-ws" && "${5:-}" == "18080:8080" && "${6:-}" == "" ]] || {
      echo "platform-kubectl: only the approved MicroFE WS event port-forward is allowed" >&2
      exit 2
    }
    exec "${KUBECTL[@]}" -n microfe-platform port-forward svc/microfe-ws 18080:8080
    ;;
  rollout)
    [[ "${2:-}" == "status" && "${3:-}" == "deployment/tce-service" && "${4:-}" == "-n" && "${5:-}" == "tce-prod" && "${6:-}" == "--timeout=180s" && "${7:-}" == "" ]] && exec "${KUBECTL[@]}" rollout status deployment/tce-service -n tce-prod --timeout=180s
    [[ "${2:-}" == "status" && "${3:-}" == "deployment/tce-frontend" && "${4:-}" == "-n" && "${5:-}" == "tce-prod" && "${6:-}" == "--timeout=180s" && "${7:-}" == "" ]] && exec "${KUBECTL[@]}" rollout status deployment/tce-frontend -n tce-prod --timeout=180s
    [[ "${2:-}" == "status" && "${3:-}" == "deployment/microfe-auth" && "${4:-}" == "-n" && "${5:-}" == "microfe-platform" && "${6:-}" == "--timeout=180s" && "${7:-}" == "" ]] && exec "${KUBECTL[@]}" rollout status deployment/microfe-auth -n microfe-platform --timeout=180s
    [[ "${2:-}" == "status" && "${3:-}" == "deployment/microfe-auth-web" && "${4:-}" == "-n" && "${5:-}" == "microfe-platform" && "${6:-}" == "--timeout=180s" && "${7:-}" == "" ]] && exec "${KUBECTL[@]}" rollout status deployment/microfe-auth-web -n microfe-platform --timeout=180s
    [[ "${2:-}" == "status" && "${3:-}" == "deployment/microfe-shell" && "${4:-}" == "-n" && "${5:-}" == "microfe-platform" && "${6:-}" == "--timeout=180s" && "${7:-}" == "" ]] && exec "${KUBECTL[@]}" rollout status deployment/microfe-shell -n microfe-platform --timeout=180s
    [[ "${2:-}" == "status" && "${3:-}" == "deployment/keycloak" && "${4:-}" == "-n" && "${5:-}" == "microfe-platform" && "${6:-}" == "--timeout=300s" && "${7:-}" == "" ]] && exec "${KUBECTL[@]}" rollout status deployment/keycloak -n microfe-platform --timeout=300s
    [[ "${2:-}" == "status" && "${3:-}" == "deployment/microfe-ws" && "${4:-}" == "-n" && "${5:-}" == "microfe-platform" && "${6:-}" == "--timeout=180s" && "${7:-}" == "" ]] && exec "${KUBECTL[@]}" rollout status deployment/microfe-ws -n microfe-platform --timeout=180s
    [[ "${2:-}" == "status" && "${3:-}" == "deployment/blue-worker" && "${4:-}" == "-n" && "${5:-}" == "blue-prod" && "${6:-}" == "--timeout=300s" && "${7:-}" == "" ]] && exec "${KUBECTL[@]}" rollout status deployment/blue-worker -n blue-prod --timeout=300s
    [[ "${2:-}" == "status" && "${3:-}" == "deployment/nghe" && "${4:-}" == "-n" && "${5:-}" == "doc-truyen-prod" && "${6:-}" == "--timeout=300s" && "${7:-}" == "" ]] && exec "${KUBECTL[@]}" rollout status deployment/nghe -n doc-truyen-prod --timeout=300s
    [[ "${2:-}" == "status" && "${3:-}" == "deployment/tai-chu" && "${4:-}" == "-n" && "${5:-}" == "doc-truyen-prod" && "${6:-}" == "--timeout=300s" && "${7:-}" == "" ]] && exec "${KUBECTL[@]}" rollout status deployment/tai-chu -n doc-truyen-prod --timeout=300s
    ;;
  scale)
    [[ "$#" -eq 6 && "${2:-}" == "deployment/microfe-auth" && "${3:-}" == "deployment/keycloak" && "${4:-}" == "--replicas=0" && "${5:-}" == "-n" && "${6:-}" == "microfe-platform" ]] || {
      echo "platform-kubectl: only scale-to-zero for Auth and Keycloak is allowed" >&2
      exit 2
    }
    exec "${KUBECTL[@]}" scale deployment/microfe-auth deployment/keycloak --replicas=0 -n microfe-platform
    ;;
  get)
    [[ "${2:-}" == "ingress" && "${3:-}" == "keycloak-public" && "${4:-}" == "-n" && "${5:-}" == "microfe-platform" && "${6:-}" == "" ]] && exec "${KUBECTL[@]}" get ingress keycloak-public -n microfe-platform
    [[ "${2:-}" == "ingress" && "${3:-}" == "microfe-public" && "${4:-}" == "-n" && "${5:-}" == "microfe-platform" && "${6:-}" == "" ]] && exec "${KUBECTL[@]}" get ingress microfe-public -n microfe-platform
    ;;
esac

echo "platform-kubectl: command is not allowlisted" >&2
exit 2
EOF
chmod 0755 /usr/local/sbin/platform-kubectl
echo "platform-kubectl policy: rollout-status-v18-doc-truyen"
cat >/usr/local/sbin/platform-crictl <<'EOF'
#!/usr/bin/env bash
# Root-owned restricted CRI interface for the platform cleanup helper.
set -euo pipefail
CRI_BIN=""
for candidate in /usr/local/bin/crictl /usr/bin/crictl /var/lib/rancher/k3s/data/current/bin/crictl; do
  if [[ -x "$candidate" ]]; then CRI_BIN="$candidate"; break; fi
done
[[ -n "$CRI_BIN" ]] || { echo "platform-crictl: crictl binary not found" >&2; exit 2; }
case "${1:-}" in
  images)
    [[ "$#" -eq 1 ]] || exit 2
    exec "$CRI_BIN" images -o json
    ;;
  ps)
    [[ "$#" -eq 1 ]] || exit 2
    exec "$CRI_BIN" ps -a -o json
    ;;
  rmi)
    [[ "$#" -eq 2 && "${2}" =~ ^sha256:[a-fA-F0-9]{64}$ ]] || {
      echo "platform-crictl: rmi requires one full sha256 image ID" >&2
      exit 2
    }
    exec "$CRI_BIN" rmi "$2"
    ;;
  *)
    echo "platform-crictl: allowed commands are images, ps, rmi <sha256:image-id>" >&2
    exit 2
    ;;
esac
EOF
chmod 0755 /usr/local/sbin/platform-crictl
cat >/etc/sudoers.d/platform-infra-runner <<EOF
$RUNNER_USER ALL=(root) NOPASSWD: /usr/local/sbin/platform-kubectl *
$RUNNER_USER ALL=(root) NOPASSWD: /usr/local/sbin/platform-crictl *
EOF
chmod 0440 /etc/sudoers.d/platform-infra-runner
visudo -cf /etc/sudoers.d/platform-infra-runner
chown -R "$RUNNER_USER:$RUNNER_USER" "$RUNNER_DIR"

# svc.sh expects to be invoked from the runner root.
cd "$RUNNER_DIR"

# Keep bootstrap idempotent: a registered runner may already have a service.
if find /etc/systemd/system -maxdepth 1 -type f -name 'actions.runner.*.service' -print -quit | grep -q .; then
  echo "Runner service already installed; reusing existing service."
else
  ./svc.sh install "$RUNNER_USER"
fi

# "start" is a no-op for a listener that is active but no longer accepts jobs.
# Restart it unless a job is running, so bootstrap can recover a hung runner.
if pgrep -f "$RUNNER_DIR/bin/Runner.Worker" >/dev/null; then
  echo "A job is running; leaving the runner service untouched."
  ./svc.sh start
else
  ./svc.sh stop
  ./svc.sh start
fi

echo "Runner bootstrap complete: $RUNNER_NAME"
