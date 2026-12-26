#!/usr/bin/env bash
# Render-time assertions for charts/aisix: what the config file, env and
# volumes look like for a given set of values, and which values the chart
# refuses. Needs helm and python3 with PyYAML.
set -euo pipefail

chart=charts/aisix
base=(-f "$chart/ci/default-values.yaml")
fails=0

render() { helm template ci "$chart" "${base[@]}" "$@"; }

# query <python expr over `docs` (the rendered manifests)> <helm args...>
query() {
  local expr=$1
  shift
  render "$@" | python3 -c '
import sys, yaml
docs = [d for d in yaml.safe_load_all(sys.stdin) if d]
dep = next(d for d in docs if d["kind"] == "Deployment")
pod = dep["spec"]["template"]["spec"]
env = {e["name"]: e for e in pod["containers"][0].get("env", [])}
vols = {v["name"] for v in pod.get("volumes", [])}
cm = next(d for d in docs if d["kind"] == "ConfigMap" and d["metadata"]["name"].endswith("-config"))
cfg = yaml.safe_load(cm["data"]["config.yaml"])
sys.exit(0 if eval(sys.argv[1]) else 1)
' "$expr"
}

check() {
  local what=$1
  shift
  if "$@"; then echo "ok   $what"; else echo "FAIL $what"; fails=$((fails + 1)); fi
}

renders() { render "$@" >/dev/null; }

# notes_say <fixed string> <helm args...>: NOTES.txt (only an install renders
# it) contains the string.
notes_say() {
  local want=$1
  shift
  helm install ci "$chart" --dry-run=client "${base[@]}" "$@" | sed -n '/^NOTES:/,$p' | grep -qF -- "$want"
}
notes_lack() {
  local unwanted=$1 out
  shift
  out=$(helm install ci "$chart" --dry-run=client "${base[@]}" "$@" | sed -n '/^NOTES:/,$p')
  [ -n "$out" ] && ! grep -qF -- "$unwanted" <<<"$out"
}

refuses() {
  local want=$1
  shift
  local out
  if out=$(render "$@" 2>&1); then return 1; fi
  grep -q -- "$want" <<<"$out"
}

check "control-plane mode mounts the mTLS bundle as files" \
  query '"cp-mtls" in vols and cfg["managed"]["cp_cert_file"] == "/etc/aisix/cp-mtls/cert.pem" and not any(n.startswith("AISIX_MANAGED__CP_") for n in env)'
check "extraEnvVars PEMs keep the env wiring: no file keys, no mount, all three PEMs from the bundle Secret" \
  query '"cp-mtls" not in vols and not any(k.startswith("cp_") and k.endswith("_file") for k in cfg["managed"]) and all(env[f"AISIX_MANAGED__CP_{s}_PEM"].get("valueFrom") or env[f"AISIX_MANAGED__CP_{s}_PEM"].get("value") for s in ("CERT", "KEY", "CA"))' \
  --set 'extraEnvVars[0].name=AISIX_MANAGED__CP_CERT_PEM' --set 'extraEnvVars[0].value=pem'
# 1.5.0 rendered the chart's own PEM variables and then the extraEnvVars ones,
# duplicate names included. Rendering the same pair keeps an upgrade's
# three-way merge from deleting both entries of a name that one side drops.
check "extraEnvVars PEMs render after the chart's own, exactly as 1.5.0 did" \
  query '[e["name"] for e in pod["containers"][0]["env"] if e["name"] == "AISIX_MANAGED__CP_CERT_PEM"] == ["AISIX_MANAGED__CP_CERT_PEM"] * 2 and pod["containers"][0]["env"][[e["name"] for e in pod["containers"][0]["env"]].index("AISIX_MANAGED__CP_CERT_PEM")]["valueFrom"]["secretKeyRef"]["name"] == "aisix-gateway-certificate"' \
  --set 'extraEnvVars[0].name=AISIX_MANAGED__CP_CERT_PEM' --set 'extraEnvVars[0].value=pem'
# extraEnvVars wins on a repeated name (Kubernetes takes the last entry), and
# the chart drops its own entry for a name new since 1.5.0: a repeated name
# breaks upgrades after a rollback and is refused by server-side apply.
new_names=(--set 'configSecrets.cache\.redis\.password.secretName=redis-auth' --set 'configSecrets.cache\.redis\.password.key=password'
  --set 'extraEnvVars[0].name=AISIX_CACHE__REDIS__PASSWORD' --set 'extraEnvVars[0].value=user' --set 'extraEnvVars[1].name=TZ' --set 'extraEnvVars[1].value=UTC')
no_dups='all(len(names) == len(set(names)) for names in ([e["name"] for e in c.get("env", [])] for c in pod["containers"] + pod.get("initContainers", [])))'
check "extraEnvVars overriding a name new since 1.5.0 leaves no repeated name (control plane)" \
  query "$no_dups and env[\"AISIX_CACHE__REDIS__PASSWORD\"] == {\"name\": \"AISIX_CACHE__REDIS__PASSWORD\", \"value\": \"user\"}" "${new_names[@]}"
check "extraEnvVars overriding a name new since 1.5.0 leaves no repeated name (standalone)" \
  query "$no_dups and env[\"AISIX_CACHE__REDIS__PASSWORD\"][\"value\"] == \"user\"" -f "$chart/ci/standalone-values.yaml" "${new_names[@]}"
# A 1.5.0 release that overrides a name 1.5.0 rendered carries it twice; an
# upgrade whose manifest carries it once deletes both entries, the override
# included. So for those names the chart's own entry stays ahead of the user's.
old_names=(--set 'extraEnvVars[0].name=AISIX_MANAGED__CP_BASE_URL' --set 'extraEnvVars[0].value=https://cp.example.com'
  --set 'extraEnvVars[1].name=AISIX_MANAGED__HEARTBEAT_INTERVAL_SECS' --set-string 'extraEnvVars[1].value=42'
  --set 'extraEnvVars[2].name=AISIX_PROXY__ADDR' --set 'extraEnvVars[2].value=0.0.0.0:8080')
check "extraEnvVars overriding a name 1.5.0 rendered keeps 1.5.0's pair, the user's entry last" \
  query '[(e["name"], e["value"]) for e in pod["containers"][0]["env"] if e["name"] in ("AISIX_MANAGED__CP_BASE_URL", "AISIX_MANAGED__HEARTBEAT_INTERVAL_SECS", "AISIX_PROXY__ADDR")] == [("AISIX_PROXY__ADDR", "0.0.0.0:3000"), ("AISIX_MANAGED__CP_BASE_URL", "https://dp-manager.example.com:7944"), ("AISIX_MANAGED__HEARTBEAT_INTERVAL_SECS", "15"), ("AISIX_MANAGED__CP_BASE_URL", "https://cp.example.com"), ("AISIX_MANAGED__HEARTBEAT_INTERVAL_SECS", "42"), ("AISIX_PROXY__ADDR", "0.0.0.0:8080")]' \
  "${old_names[@]}"
check "1.5.0 never rendered control-plane names in standalone mode, so none repeats there" \
  query "$no_dups" -f "$chart/ci/standalone-values.yaml" "${old_names[@]:0:8}"
check "configSecrets becomes a secretKeyRef env var" \
  query 'env["AISIX_CACHE__REDIS__PASSWORD"]["valueFrom"]["secretKeyRef"] == {"name": "redis-auth", "key": "password"}' \
  --set 'configSecrets.cache\.redis\.password.secretName=redis-auth' --set 'configSecrets.cache\.redis\.password.key=password'
check "the default render has no envFrom" \
  query '"envFrom" not in pod["containers"][0]'
check "extraEnvVarsSecret imports every key of that Secret through envFrom" \
  query 'pod["containers"][0]["envFrom"] == [{"secretRef": {"name": "gateway-env"}}]' \
  --set extraEnvVarsSecret=gateway-env
check "extraEnvVarsCM renders before extraEnvVarsSecret, so the Secret wins a repeated key" \
  query 'pod["containers"][0]["envFrom"] == [{"configMapRef": {"name": "gateway-env"}}, {"secretRef": {"name": "gateway-env-secret"}}]' \
  --set extraEnvVarsCM=gateway-env --set extraEnvVarsSecret=gateway-env-secret
check "extraEnvVars still renders its own env entries alongside an envFrom secret" \
  query 'env["TZ"] == {"name": "TZ", "value": "UTC"} and pod["containers"][0]["envFrom"] == [{"secretRef": {"name": "gateway-env"}}]' \
  --set extraEnvVarsSecret=gateway-env --set 'extraEnvVars[0].name=TZ' --set 'extraEnvVars[0].value=UTC'
check "config values land in the file, list-typed ones included" \
  query 'cfg["observability"]["heap_profiling"]["auto_dump"]["thresholds"] == [0.7, 0.95] and cfg["proxy"]["request_id"]["accept_headers"] == ["x-aisix-request-id", "x-request-id"]' \
  -f "$chart/ci/config-values.yaml"
check "standalone mode renders no etcd or managed section" \
  query '"etcd" not in cfg and "managed" not in cfg and cfg["admin"] == {"enabled": False} and cfg["resources_file"]' \
  -f "$chart/ci/standalone-values.yaml"
admin_on=(-f "$chart/ci/standalone-values.yaml" --set admin.enabled=true --set 'admin.keys={k1,k2}')
check "admin disabled by default: admin.enabled false in the file, no admin port, env, Service or Secret" \
  query 'cfg["admin"] == {"enabled": False} and not any(p["name"] == "admin" for p in pod["containers"][0]["ports"]) and "AISIX_ADMIN__ADMIN_KEYS" not in env and not any(d["metadata"]["name"].endswith("-admin") for d in docs)' \
  -f "$chart/ci/standalone-values.yaml"
check "admin enabled: file binds the port, keys come from the chart Secret as env, ClusterIP Service on the admin port" \
  query 'cfg["admin"] == {"enabled": True, "addr": "0.0.0.0:3001"} and {"name": "admin", "containerPort": 3001, "protocol": "TCP"} in pod["containers"][0]["ports"] and env["AISIX_ADMIN__ADMIN_KEYS"]["valueFrom"]["secretKeyRef"] == {"name": "ci-aisix-admin", "key": "admin-keys"} and next(d for d in docs if d["kind"] == "Secret" and d["metadata"]["name"] == "ci-aisix-admin")["stringData"] == {"admin-keys": "k1,k2"} and next(d for d in docs if d["kind"] == "Service" and d["metadata"]["name"] == "ci-aisix-admin")["spec"]["type"] == "ClusterIP" and "k1" not in cm["data"]["config.yaml"] and all(p["name"] != "admin" for d in docs if d["kind"] == "Service" and d["metadata"]["name"] == "ci-aisix" for p in d["spec"]["ports"])' \
  "${admin_on[@]}"
check "admin with existingSecret reads that Secret and renders none of its own" \
  query 'env["AISIX_ADMIN__ADMIN_KEYS"]["valueFrom"]["secretKeyRef"] == {"name": "my-admin", "key": "keys"} and not any(d["kind"] == "Secret" and d["metadata"]["name"].endswith("-admin") for d in docs)' \
  -f "$chart/ci/standalone-values.yaml" --set admin.enabled=true --set admin.existingSecret=my-admin --set admin.existingSecretKey=keys
admin_tls=("${admin_on[@]}" --set admin.tls.secretName=admin-cert)
check "admin.tls.secretName serves the Admin API over TLS from that Secret, mounted read-only where the file points" \
  query 'cfg["admin"]["tls"] == {"cert_file": "/etc/aisix/admin-tls/tls.crt", "key_file": "/etc/aisix/admin-tls/tls.key"} and {"name": "admin-tls", "secret": {"secretName": "admin-cert"}} in pod["volumes"] and {"name": "admin-tls", "mountPath": "/etc/aisix/admin-tls", "readOnly": True} in pod["containers"][0]["volumeMounts"]' \
  "${admin_tls[@]}"
check "admin.tls.postQuantumKeyExchange renders post_quantum_key_exchange in admin.tls" \
  query 'cfg["admin"]["tls"]["post_quantum_key_exchange"] is False' "${admin_tls[@]}" --set admin.tls.postQuantumKeyExchange=false
check "admin.tls is ignored while the Admin API is off" \
  query 'cfg["admin"] == {"enabled": False} and "admin-tls" not in vols' -f "$chart/ci/standalone-values.yaml" --set admin.tls.secretName=admin-cert
check "a release whose values predate admin.tls renders plain HTTP" \
  query '"tls" not in cfg["admin"] and "admin-tls" not in vols' "${admin_on[@]}" -f <(printf 'admin:\n  tls: null\n')
check "NOTES say the Admin API is not exposed while it is off" \
  notes_say "The admin API is not exposed" -f "$chart/ci/standalone-values.yaml"
check "NOTES point at the admin Service over HTTP when the Admin API is on" \
  notes_say "curl http://localhost:3001/admin/v1/models" "${admin_on[@]}"
check "NOTES point at the admin Service over HTTPS with admin.tls" \
  notes_say "curl -k https://localhost:3001/admin/v1/models" "${admin_tls[@]}"
check "NOTES no longer claim the Admin API is not exposed when it is on" \
  notes_lack "not exposed" "${admin_on[@]}"
check "admin enabled without keys is refused" \
  refuses "admin.enabled requires admin keys" -f "$chart/ci/standalone-values.yaml" --set admin.enabled=true
check "admin enabled with a control plane is refused" \
  refuses "has no Admin API" --set admin.enabled=true --set 'admin.keys={k1}'
check "an admin key containing a comma is refused" \
  refuses "cannot contain a comma" -f "$chart/ci/standalone-values.yaml" --set admin.enabled=true --set 'admin.keys[0]=a\,b'
check "a chart-owned key under config is refused" \
  refuses "use containerPorts.proxy" --set config.proxy.addr=0.0.0.0:1
check "a credential under config is refused" \
  refuses "set it through configSecrets.cache.redis.password" --set config.cache.redis.password=x
check "a dotted key under config is refused" \
  refuses "contains a dot" --set 'config.cache\.redis\.password=x'
check "configSecrets outside the allow-list is refused" \
  refuses "not a credential-bearing setting" --set 'configSecrets.upstream\.timeout_ms.secretName=a' --set 'configSecrets.upstream\.timeout_ms.key=b'
check "the default render sets no resources" \
  query '"resources" not in pod["containers"][0]'
check "a CPU-utilization HPA without resources.requests.cpu is refused" \
  refuses "requires resources.requests.cpu" --set autoscaling.enabled=true
check "a memory-utilization HPA without resources.requests.memory is refused" \
  refuses "requires resources.requests.memory" --set autoscaling.enabled=true --set autoscaling.targetCPUUtilizationPercentage=null --set autoscaling.targetMemoryUtilizationPercentage=80 --set resources.requests.cpu=1
check "an HPA renders once the matching requests are set" \
  renders --set autoscaling.enabled=true --set autoscaling.targetMemoryUtilizationPercentage=80 --set resources.requests.cpu=1 --set resources.requests.memory=1Gi
check "an HPA with only extraMetrics needs no requests" \
  renders --set autoscaling.enabled=true --set autoscaling.targetCPUUtilizationPercentage=null --set 'autoscaling.extraMetrics[0].type=Pods' --set 'autoscaling.extraMetrics[0].pods.metric.name=aisix_llm_requests_per_second' --set 'autoscaling.extraMetrics[0].pods.target.type=AverageValue' --set-string 'autoscaling.extraMetrics[0].pods.target.averageValue=10'
check "a CPU-utilization Resource metric in extraMetrics without resources.requests.cpu is refused" \
  refuses "requires resources.requests.cpu" --set autoscaling.enabled=true --set autoscaling.targetCPUUtilizationPercentage=null --set 'autoscaling.extraMetrics[0].type=Resource' --set 'autoscaling.extraMetrics[0].resource.name=cpu' --set 'autoscaling.extraMetrics[0].resource.target.type=Utilization' --set 'autoscaling.extraMetrics[0].resource.target.averageUtilization=70'
check "a memory-utilization ContainerResource metric in extraMetrics without resources.requests.memory is refused" \
  refuses "requires resources.requests.memory" --set autoscaling.enabled=true --set autoscaling.targetCPUUtilizationPercentage=null --set 'autoscaling.extraMetrics[0].type=ContainerResource' --set 'autoscaling.extraMetrics[0].containerResource.name=memory' --set 'autoscaling.extraMetrics[0].containerResource.container=aisix' --set 'autoscaling.extraMetrics[0].containerResource.target.type=Utilization' --set 'autoscaling.extraMetrics[0].containerResource.target.averageUtilization=70'
check "a KEDA cpu Utilization trigger without resources.requests.cpu is refused" \
  refuses "requires resources.requests.cpu" --set keda.enabled=true --set autoscaling.enabled=false --set 'keda.triggers[0].type=cpu' --set 'keda.triggers[0].metricType=Utilization' --set-string 'keda.triggers[0].metadata.value=60'
check "a KEDA memory Utilization trigger without resources.requests.memory is refused" \
  refuses "requires resources.requests.memory" --set keda.enabled=true --set autoscaling.enabled=false --set 'keda.triggers[0].type=memory' --set 'keda.triggers[0].metricType=Utilization' --set-string 'keda.triggers[0].metadata.value=60' --set resources.requests.cpu=1
check "a KEDA cpu trigger with metricType omitted counts as Utilization and is refused" \
  refuses "requires resources.requests.cpu" --set keda.enabled=true --set autoscaling.enabled=false --set 'keda.triggers[0].type=cpu' --set-string 'keda.triggers[0].metadata.value=60'
check "a KEDA cpu AverageValue trigger needs no request" \
  renders --set keda.enabled=true --set autoscaling.enabled=false --set 'keda.triggers[0].type=cpu' --set 'keda.triggers[0].metricType=AverageValue' --set-string 'keda.triggers[0].metadata.value=500m'
check "KEDA cpu and memory Utilization triggers render once the requests are set, with string metadata values" \
  query 'all(t["metadata"]["value"] == "60" for t in next(d for d in docs if d["kind"] == "ScaledObject")["spec"]["triggers"])' --set keda.enabled=true --set autoscaling.enabled=false --set 'keda.triggers[0].type=cpu' --set-string 'keda.triggers[0].metadata.value=60' --set 'keda.triggers[1].type=memory' --set-string 'keda.triggers[1].metadata.value=60' --set resources.requests.cpu=1 --set resources.requests.memory=1Gi
check "a KEDA cpu trigger with metricType omitted renders metricType Utilization" \
  query 'next(d for d in docs if d["kind"] == "ScaledObject")["spec"]["triggers"][0]["metricType"] == "Utilization"' --set keda.enabled=true --set autoscaling.enabled=false --set 'keda.triggers[0].type=cpu' --set-string 'keda.triggers[0].metadata.value=60' --set resources.requests.cpu=1
check "a KEDA cpu trigger keeps an explicit metricType" \
  query 'next(d for d in docs if d["kind"] == "ScaledObject")["spec"]["triggers"][0]["metricType"] == "AverageValue"' --set keda.enabled=true --set autoscaling.enabled=false --set 'keda.triggers[0].type=cpu' --set 'keda.triggers[0].metricType=AverageValue' --set-string 'keda.triggers[0].metadata.value=500m'
check "a KEDA prometheus trigger needs no request" \
  renders --set keda.enabled=true --set autoscaling.enabled=false --set 'keda.triggers[0].type=prometheus' --set 'keda.triggers[0].metadata.serverAddress=http://p:9090' --set 'keda.triggers[0].metadata.query=up' --set-string 'keda.triggers[0].metadata.threshold=1'
check "upstream.tls.post_quantum_key_exchange defaults to true" \
  query 'cfg["upstream"]["tls"]["post_quantum_key_exchange"] is True'
check "upstream.tls.post_quantum_key_exchange accepts false" \
  query 'cfg["upstream"]["tls"]["post_quantum_key_exchange"] is False' --set config.upstream.tls.post_quantum_key_exchange=false
check "listener tls omits post_quantum_key_exchange when postQuantumKeyExchange is unset" \
  query '"post_quantum_key_exchange" not in cfg["proxy"]["listeners"][0]["tls"]' -f "$chart/ci/listeners-values.yaml"
check "listener tls.postQuantumKeyExchange renders post_quantum_key_exchange in proxy.listeners" \
  query 'cfg["proxy"]["listeners"][0]["tls"]["post_quantum_key_exchange"] is False' -f "$chart/ci/listeners-values.yaml" --set 'listeners[0].tls.postQuantumKeyExchange=false'
check "listener tls.postQuantumKeyExchange=null omits post_quantum_key_exchange" \
  query '"post_quantum_key_exchange" not in cfg["proxy"]["listeners"][0]["tls"]' -f "$chart/ci/listeners-values.yaml" -f <(printf 'listeners:\n  - name: https\n    containerPort: 3443\n    servicePort: 443\n    tls:\n      secretName: aisix-ci-proxy-tls\n      postQuantumKeyExchange: null\n')
check "listener tls.minVersion and keyExchangeGroups render the handshake policy in proxy.listeners" \
  query 'cfg["proxy"]["listeners"][0]["tls"]["min_version"] == "TLSv1.3" and cfg["proxy"]["listeners"][0]["tls"]["key_exchange_groups"] == ["X25519MLKEM768", "secp384r1"]' \
  -f "$chart/ci/listeners-values.yaml" --set 'listeners[0].tls.minVersion=TLSv1.3' --set 'listeners[0].tls.keyExchangeGroups={X25519MLKEM768,secp384r1}'
check "admin.tls.minVersion and keyExchangeGroups render the handshake policy in admin.tls" \
  query 'cfg["admin"]["tls"]["min_version"] == "TLSv1.3" and cfg["admin"]["tls"]["key_exchange_groups"] == ["X25519MLKEM768"]' \
  "${admin_tls[@]}" --set admin.tls.minVersion=TLSv1.3 --set 'admin.tls.keyExchangeGroups={X25519MLKEM768}'
check "config.upstream.tls handshake policy lands in upstream.tls" \
  query 'cfg["upstream"]["tls"]["min_version"] == "TLSv1.3" and cfg["upstream"]["tls"]["key_exchange_groups"] == ["X25519MLKEM768", "secp384r1"]' \
  -f "$chart/ci/config-values.yaml"
check "an unset handshake policy renders no key on any TLS block" \
  query 'not any(k in t for t in (cfg["proxy"]["listeners"][0]["tls"], cfg["admin"]["tls"], cfg["upstream"]["tls"]) for k in ("min_version", "key_exchange_groups"))' \
  "${admin_tls[@]}" -f "$chart/ci/listeners-values.yaml"
app=$(awk '/^appVersion:/ {gsub(/"/, "", $2); print $2}' "$chart/Chart.yaml")
image_is() {
  local want=$1
  shift
  query "pod[\"containers\"][0][\"image\"] == \"docker.io/api7/aisix:$want\"" "$@"
}
check "the default image is the appVersion tag" image_is "$app"
check "image.fips appends -fips to the appVersion tag" image_is "$app-fips" --set image.fips=true
check "image.fips appends -fips to a set image.tag" image_is "1.2.3-fips" --set image.fips=true --set image.tag=1.2.3
check "image.fips goes before a pinned digest" \
  image_is "1.2.3-fips@sha256:abc" --set image.fips=true --set image.tag=1.2.3@sha256:abc
check "a pinned digest is left alone without image.fips" \
  image_is "1.2.3@sha256:abc" --set image.tag=1.2.3@sha256:abc
check "NOTES name a Secret whose name is a number as written" \
  notes_say "(from Secret 20261225)" -f <(printf 'controlPlane: {enabled: false}\nstandalone: {existingSecret: 20261225}\n')
check "string fields fed from values stay strings" \
  python3 .github/scripts/aisix-string-fields.py

[ "$fails" -eq 0 ] || { echo "$fails render check(s) failed"; exit 1; }
