#!/usr/bin/env bash
# Render-time assertions for charts/gateway. Needs helm and python3 with PyYAML.
set -euo pipefail

chart=charts/gateway
fails=0

# query <python expr over `docs`, `pod`, `env`, `cfg`> <helm args...>
query() {
  local expr=$1
  shift
  helm template ci "$chart" "$@" | python3 -c '
import sys, yaml
docs = [d for d in yaml.safe_load_all(sys.stdin) if d]
wl = next(d for d in docs if d["kind"] in ("Deployment", "DaemonSet"))
pod = wl["spec"]["template"]["spec"]
gw = pod["containers"][0]
env = {e["name"]: e for e in gw.get("env") or []}
cm = next(d for d in docs if d["kind"] == "ConfigMap" and "config.yaml" in d.get("data", {}))
cfg = yaml.safe_load(cm["data"]["config.yaml"])
keys = {k["name"]: k["key"] for k in cfg["deployment"]["admin"]["admin_key"]}
sys.exit(0 if eval(sys.argv[1]) else 1)
' "$expr"
}

check() {
  local what=$1
  shift
  if "$@"; then echo "ok   $what"; else echo "FAIL $what"; fails=$((fails + 1)); fi
}

secret=(--set admin.credentials.secretName=gw-admin-keys)
from_secret='lambda name, key: env[name]["valueFrom"]["secretKeyRef"] == {"name": "gw-admin-keys", "key": key}'

for kind in Deployment DaemonSet; do
  check "$kind: admin.credentials.secretName makes admin_key reference the env vars APISIX substitutes" \
    query 'keys == {"admin": "${{APISIX_ADMIN_KEY}}", "viewer": "${{APISIX_VIEWER_KEY}}"}' "${secret[@]}" --set apisix.kind=$kind
  check "$kind: admin.credentials.secretName injects both env vars from the Secret's admin and viewer keys" \
    query "($from_secret)('APISIX_ADMIN_KEY', 'admin') and ($from_secret)('APISIX_VIEWER_KEY', 'viewer')" "${secret[@]}" --set apisix.kind=$kind
done
check "without secretName admin_key carries the inline credentials and no key env vars" \
  query 'keys == {"admin": "a", "viewer": "v"} and "APISIX_ADMIN_KEY" not in env and "APISIX_VIEWER_KEY" not in env' \
  --set admin.credentials.admin=a --set admin.credentials.viewer=v

[ "$fails" -eq 0 ] || { echo "$fails render check(s) failed"; exit 1; }
