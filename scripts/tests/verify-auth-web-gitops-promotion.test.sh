#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
python3 "$ROOT/scripts/verify-gitops-ready-dispatch.py" --self-test
python3 "$ROOT/scripts/validate-workflow-contracts.py"

echo "Auth Web GitOps promotion regression contracts passed."
