#!/usr/bin/env bash
# Runs the real provisioning branch of platform-kubectl against a mocked kubectl.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/kubectl" <<'MOCK'
#!/usr/bin/env bash
case "$*" in
  *"get secret"*) [[ ! -e "$DIR/get-fails" ]] || exit 1; cat "$DIR/live" ;;
  *"create secret"*) jq -Rn '{data: ([inputs | capture("^(?<key>[^=]+)=(?<value>.*)$") | .value |= @base64] | from_entries)}' ;;
  *apply*) cat > "$DIR/new"; mv "$DIR/new" "$DIR/live" ;;
  *) exit 9 ;;
esac
MOCK
chmod +x "$tmp/kubectl"
{
  # shellcheck disable=SC2016
  echo 'set -euo pipefail; KUBECTL=("$DIR/kubectl"); case "$1" in'
  awk '/^  provision-doc-truyen-secret\)$/ {on=1} on {print} on && /^    ;;$/ {exit}' "$root/scripts/bootstrap-runner.sh"
  echo 'esac'
} > "$tmp/helper"

provision() { printf '%s\n%s\n' "$1" "$2" | DIR="$tmp" bash "$tmp/helper" provision-doc-truyen-secret > "$tmp/out" 2>&1; }
value() { jq -r --arg k "$1" '.data[$k] // "" | @base64d' "$tmp/live"; }
: > "$tmp/live"
given=abcdefghijklmnopqrstuvwxyz
url='mongodb+srv://u:p@cluster.example/?a=b'

provision "" ""
generated="$(value WORKER_TOKEN)"
[[ "$generated" =~ ^[0-9a-f]{64}$ && -z "$(value MONGO_URL)" ]]
if grep -qF "$generated" "$tmp/out"; then echo "The generated token was printed." >&2; exit 1; fi
provision "" "$url"
[[ "$(value WORKER_TOKEN)" == "$generated" && "$(value MONGO_URL)" == "$url" ]]
provision "$given" ""
[[ "$(value WORKER_TOKEN)" == "$given" && "$(value MONGO_URL)" == "$url" ]]

# Bad input and an unreadable cluster change nothing.
cp "$tmp/live" "$tmp/before"
if provision short ""; then exit 1; fi
if provision "" "mongodb://localhost"; then exit 1; fi
touch "$tmp/get-fails"
if provision "" ""; then exit 1; fi
cmp "$tmp/before" "$tmp/live"
echo "Doc Truyen Secret provisioning tests passed."
