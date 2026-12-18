#!/usr/bin/env bash
# Checks the generated Admin API keys of charts/gateway against a running
# gateway: a release on the old inline default keys gets new keys and restarted
# pods on upgrade, a later upgrade keeps the key and the pods, and an upgrade
# after the generated Secret was deleted fails without touching the pods.
# KUBE_CONTEXT selects a kube context.
set -euo pipefail

ns=${NAMESPACE:-gateway-admin-keys}
release=gw
secret=$release-gateway-admin-credentials
public_key=edd1c9f034335f136f87ad84b625c8f1
public_viewer_key=4054f7cf07e344346cd3f287985e76a2
pf_pid=

k() { kubectl ${KUBE_CONTEXT:+--context "$KUBE_CONTEXT"} -n "$ns" "$@"; }
h() { helm ${KUBE_CONTEXT:+--kube-context "$KUBE_CONTEXT"} -n "$ns" "$@"; }

cleanup() {
  status=$?
  [ -n "$pf_pid" ] && kill "$pf_pid" 2>/dev/null || true
  if [ "$status" -ne 0 ]; then
    k get pods -o wide || true
    k logs -l app.kubernetes.io/name=gateway --tail=100 || true
  fi
  h uninstall "$release" --wait >/dev/null 2>&1 || true
  kubectl ${KUBE_CONTEXT:+--context "$KUBE_CONTEXT"} delete namespace "$ns" --wait=false >/dev/null 2>&1 || true
}
upgrade() {
  h upgrade --install "$release" charts/gateway --wait --timeout 5m \
    --set etcd.enabled=true \
    --set admin.enabled=true \
    --set apisix.extraEnvVars[0].name=API7_SKIP_FIRST_HEARTBEAT_DEBUG \
    --set-string apisix.extraEnvVars[0].value=true "$@" >/dev/null || return 1
  k rollout status "deployment/$release-gateway" --timeout 5m >/dev/null || return 1
  # a pod of the previous rollout may still be terminating and serving through the Service
  for _ in $(seq 120); do
    [ "$(k get pods -l "app.kubernetes.io/name=gateway,app.kubernetes.io/instance=$release" -o name | wc -l)" -eq 1 ] && return 0
    sleep 1
  done
  echo "the previous gateway pod did not terminate" >&2
  return 1
}

gateway_pods() {
  k get pods -l "app.kubernetes.io/name=gateway,app.kubernetes.io/instance=$release" \
    -o jsonpath='{.items[*].metadata.uid}'
}

stored_key() { k get secret "$secret" -o jsonpath="{.data.${1:-admin}}" | base64 -d; }

port_forward() {
  if [ -n "$pf_pid" ]; then
    kill "$pf_pid" 2>/dev/null || true
    wait "$pf_pid" 2>/dev/null || true
  fi
  k port-forward "svc/$release-gateway-admin" 19180:9180 >/dev/null 2>&1 &
  pf_pid=$!
  for _ in $(seq 30); do
    curl -s -o /dev/null --max-time 5 http://127.0.0.1:19180 && return 0
    sleep 1
  done
  echo "port-forward to the Admin API did not come up" >&2
  return 1
}

expect_status() {
  local want=$1 key=$2 got
  got=$(curl -s -o /dev/null --max-time 10 -w '%{http_code}' -H "X-API-KEY: $key" http://127.0.0.1:19180/apisix/admin/routes)
  if [ "$got" != "$want" ]; then
    echo "Admin API returned $got, expected $want" >&2
    return 1
  fi
}

kubectl ${KUBE_CONTEXT:+--context "$KUBE_CONTEXT"} create namespace "$ns" >/dev/null
# armed only now, so that a namespace that already existed is never cleaned up
trap cleanup EXIT

echo "install with the old default keys inline"
upgrade --set admin.credentials.admin=$public_key --set admin.credentials.viewer=$public_viewer_key
pods0=$(gateway_pods)
port_forward
expect_status 200 "$public_key"

echo "upgrade to generated keys: new keys, pods restarted, the public key is rejected"
upgrade
key1=$(stored_key)
[ ${#key1} -eq 32 ]
viewer1=$(stored_key viewer)
[ ${#viewer1} -eq 32 ]
pods1=$(gateway_pods)
[ "$pods1" != "$pods0" ]
port_forward
expect_status 200 "$key1"
expect_status 200 "$viewer1"
expect_status 401 "$public_key"
expect_status 401 "$public_viewer_key"

echo "upgrade: key and pods are kept"
upgrade
[ "$(stored_key)" = "$key1" ]
[ "$(stored_key viewer)" = "$viewer1" ]
[ "$(gateway_pods)" = "$pods1" ]
port_forward
expect_status 200 "$key1"
expect_status 200 "$viewer1"

echo "upgrade after deleting the Secret fails and leaves the pods alone"
k delete secret "$secret" >/dev/null
if out=$(upgrade 2>&1); then
  echo "the upgrade succeeded without the generated Secret" >&2
  exit 1
fi
grep -q "ADMIN KEY ERROR" <<<"$out"
[ "$(gateway_pods)" = "$pods1" ]
port_forward
expect_status 200 "$key1"

echo "ok"
