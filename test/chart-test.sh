#!/usr/bin/env bash
# Renders the chart as committed, not as it sits on disk, so that a file left
# out by .gitignore is noticed. Needs helm and git.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d "${TMPDIR:-/tmp}/chart-test.XXXXXX")"; trap 'rm -rf "$tmp"' EXIT
git archive HEAD charts | tar -x -C "$tmp"
fail() { echo "FAIL: $1" >&2; exit 1; }
render() { helm template ha "$tmp/charts/housing-authority" -n ns "$@"; }
has() { grep -qF -- "$1" <<< "$out" || fail "missing: $1"; }

out="$(render)"
for name in ha-env ha-registry; do
    has "  name: $name"
    has "name: $name" # referenced by workspaces
done
[ "$(grep -c '^kind: Secret$' <<< "$out")" = 2 ] || fail "expected two Secrets"
has 'KUBERNETES_PULL_SECRETS_ENABLED: "false"'

cat > "$tmp/values.yaml" <<'YAML'
secrets: {env: {PORT: 8080}}
workspace: {uid: 1000650000, nodeSelector: {disk: ssd, zone: a}, tolerations: [{key: gpu, operator: Exists}]}
deployNamespaces: [dev]
YAML
out="$(render -f "$tmp/values.yaml")"
has 'value: "1000650000"'
has 'PORT: "ODA4MA=="'
has 'NODE_SELECTOR: "disk=ssd,zone=a"'
has 'name: ns-ha-edit'
[ "$(grep -c 'tolerations: \[{"key":"gpu"' <<< "$out")" = 3 ] || fail "tolerations should be on the workspace, the check and the sync"
echo "chart-test: ok"
