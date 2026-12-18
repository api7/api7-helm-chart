{{/* vim: set filetype=mustache: */}}
{{/*
Expand the name of the chart.
*/}}
{{- define "apisix.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "apisix.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "apisix.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "apisix.labels" -}}
helm.sh/chart: {{ include "apisix.chart" . }}
{{ include "apisix.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "apisix.selectorLabels" -}}
{{- if .Values.gateway.labelsOverride }}
{{- tpl (.Values.gateway.labelsOverride | toYaml) . }}
{{- else }}
app.kubernetes.io/name: {{ include "apisix.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "apisix.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "apisix.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Renders a value that contains template.
Usage:
{{ include "apisix.tplvalues.render" ( dict "value" .Values.path.to.the.Value "context" $) }}
*/}}
{{- define "apisix.tplvalues.render" -}}
    {{- if typeIs "string" .value }}
        {{- tpl .value .context }}
    {{- else }}
        {{- tpl (.value | toYaml) .context }}
    {{- end }}
{{- end -}}

{{- define "apisix.basePluginAttrs" -}}
{{- if .Values.serviceMonitor.enabled }}
prometheus:
  export_addr:
    ip: 0.0.0.0
    port: {{ .Values.serviceMonitor.containerPort }}
  export_uri: {{ .Values.serviceMonitor.path }}
  metric_prefix: {{ .Values.serviceMonitor.metricPrefix }}
{{- end }}
{{- end -}}

{{- define "apisix.pluginAttrs" -}}
{{- merge .Values.pluginAttrs (include "apisix.basePluginAttrs" . | fromYaml) | toYaml -}}
{{- end -}}

{{/*
Scheme to use while connecting etcd
*/}}
{{- define "apisix.etcd.auth.scheme" -}}
{{- if .Values.etcd.auth.tls.enabled }}
{{- "https" }}
{{- else }}
{{- "http" }}
{{- end }}
{{- end }}

{{/*
Returns "true" when this release renders Admin API keys: only the traditional
role has an Admin API (a fallback_cp in read mode makes the gateway a
data_plane), and apisix.enableCustomizedConfig replaces the rendered
configuration.
*/}}
{{- define "apisix.admin.credentials.enabled" -}}
{{- $dataPlane := and .Values.deployment.fallback_cp (ne .Values.deployment.fallback_cp.mode "write") -}}
{{- if and .Values.apisix.enabled (not $dataPlane) (not .Values.apisix.enableCustomizedConfig) -}}
true
{{- end -}}
{{- end -}}

{{/*
Name of the Secret that holds the keys the chart generates.
*/}}
{{- define "apisix.admin.credentials.generatedSecretName" -}}
{{- printf "%s-admin-credentials" (include "apisix.fullname" .) -}}
{{- end -}}

{{/*
Where a key comes from. Call with (dict "role" "admin|viewer" "context" $).
  secret     the Secret named in admin.credentials.secretName
  inline     the value of admin.credentials.<role>
  generated  the Secret the chart generates (the value is empty)
*/}}
{{- define "apisix.admin.credentials.source" -}}
{{- $c := .context.Values.admin.credentials -}}
{{- if $c.secretName -}}
secret
{{- else if index $c .role -}}
inline
{{- else -}}
generated
{{- end -}}
{{- end -}}

{{/*
Returns "true" when the chart generates at least one key.
*/}}
{{- define "apisix.admin.credentials.generated" -}}
{{- if include "apisix.admin.credentials.enabled" . -}}
{{- range $role := list "admin" "viewer" -}}
{{- if eq (include "apisix.admin.credentials.source" (dict "role" $role "context" $)) "generated" -}}
true
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
Data of the generated Secret, as YAML. A key already stored in the Secret is
kept, so helm upgrade never changes it; a missing key is generated on install.
On an upgrade that can read the cluster, a missing key whose environment
variable the live ConfigMap already references fails the release, as in
apache/apisix-helm-chart#1036: the ConfigMap would not change, so the running
pods would keep the old key while pods started later take the new one. A
missing key that the live ConfigMap does not reference yet is generated, and
the ConfigMap change restarts the pods. That is the case, for example, when the
release took the key from admin.credentials before (such as the publicly known
keys that earlier chart versions set as defaults) or rendered no admin key.
With admin.enabled false no client can use the keys, so missing ones are
generated in any case.
lookup returns nothing when the chart is rendered without access to the
cluster (helm template, client-side --dry-run, Argo CD), so a new key is
generated on every such render; those setups need admin.credentials.secretName.
*/}}
{{- define "apisix.admin.credentials.generatedData" -}}
{{- $name := include "apisix.admin.credentials.generatedSecretName" . -}}
{{- $existing := (lookup "v1" "Secret" .Release.Namespace $name).data | default dict -}}
{{- $liveConfig := get ((lookup "v1" "ConfigMap" .Release.Namespace (include "apisix.fullname" .)).data | default dict) "config.yaml" | default "" -}}
{{- $placeholders := dict "admin" "${{APISIX_ADMIN_KEY}}" "viewer" "${{APISIX_VIEWER_KEY}}" -}}
{{- $data := dict -}}
{{- range $role := list "admin" "viewer" -}}
{{- if eq (include "apisix.admin.credentials.source" (dict "role" $role "context" $)) "generated" -}}
{{- if get $existing $role -}}
{{- $_ := set $data $role (index $existing $role) -}}
{{- else if and $.Release.IsUpgrade $.Values.admin.enabled (include "apisix.lookupAvailable" $) (contains (get $placeholders $role) $liveConfig) -}}
{{- fail (printf "\nADMIN KEY ERROR: the Secret %s/%s does not contain the %s key that this chart generates, but the current configuration of this release already references that key. A new key would not change that configuration, so it would only reach pods started later, and running pods could keep accepting a different key.\nRestore the Secret with the key your Admin API clients use, or set the key and upgrade again, with one of:\n  --set admin.credentials.%s=<key>\n  --set admin.credentials.secretName=<a Secret with the keys \"admin\" and \"viewer\">\nSee \"Admin API keys\" in the chart README." $.Release.Namespace $name $role $role) -}}
{{- else -}}
{{- $_ := set $data $role (randAlphaNum 32 | b64enc) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- toYaml $data -}}
{{- end -}}

{{/*
Returns "true" when lookup reads the cluster. A real upgrade normally finds the
ConfigMap kube-root-ca.crt (published into every namespace since Kubernetes
1.20, unless that controller is turned off), this release's own ConfigMap, or
Helm's record of the previous revision (Secret or ConfigMap storage driver).
None of them is found when Helm renders without the cluster: helm template
(also with --is-upgrade), helm upgrade --dry-run=client, and helm diff on
Helm 3.
*/}}
{{- define "apisix.lookupAvailable" -}}
{{- $ns := .Release.Namespace -}}
{{- $previous := printf "sh.helm.release.v1.%s.v%d" .Release.Name (sub (int .Release.Revision) 1) -}}
{{- if or (lookup "v1" "ConfigMap" $ns "kube-root-ca.crt") (lookup "v1" "ConfigMap" $ns (include "apisix.fullname" .)) (lookup "v1" "Secret" $ns $previous) (lookup "v1" "ConfigMap" $ns $previous) -}}
true
{{- end -}}
{{- end -}}

{{/*
Fails when admin.credentials.secretName names a Secret that this chart
generated for this release, also under an earlier fullname: the chart does not
render it when secretName is set, so Helm would delete it while the pods still
reference it. The generated Secret is recognised by its component label
together with this release's annotations, so a Secret created by hand or
rendered by a parent chart keeps working; without cluster access nothing is
checked.
*/}}
{{- define "apisix.admin.credentials.validate" -}}
{{- with .Values.admin.credentials.secretName -}}
{{- $live := lookup "v1" "Secret" $.Release.Namespace (toString .) -}}
{{- $annotations := dig "metadata" "annotations" dict $live -}}
{{- $component := get (dig "metadata" "labels" dict $live) "app.kubernetes.io/component" -}}
{{- if and (eq $component "admin-credentials") (eq (get $annotations "meta.helm.sh/release-name") $.Release.Name) (eq (get $annotations "meta.helm.sh/release-namespace") $.Release.Namespace) -}}
{{- fail (printf "\nADMIN KEY ERROR: admin.credentials.secretName names the Secret %s/%s, which this chart generated for this release. Helm would delete it, because the chart does not render it when secretName is set, and the gateway pods could no longer start. To keep the generated keys, leave admin.credentials.secretName empty; to manage the keys yourself, copy them into a Secret that this chart does not generate and set secretName to that." $.Release.Namespace (toString .)) -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
Expand a port value (which may contain a port range) into a list of individual
port numbers for K8s resource definitions.
Input: a string like "2000-2100" or "127.0.0.1:2000-2100" or "9100"
Output: JSON {"ports": [2000, 2001, ..., 2100]}
*/}}
{{- define "gateway.expandPorts" -}}
{{- $result := list -}}
{{- $s := . | toString -}}
{{- $portPart := splitList ":" $s | last -}}
{{- if contains "-" $portPart -}}
  {{- $bounds := splitList "-" $portPart -}}
  {{- $start := index $bounds 0 | trim | int -}}
  {{- $end := index $bounds 1 | trim | int -}}
  {{- if gt $start $end -}}
    {{- $tmp := $start -}}
    {{- $start = $end -}}
    {{- $end = $tmp -}}
  {{- end -}}
  {{- $count := add1 (sub $end $start) | int -}}
  {{- range $i := until $count -}}
    {{- $result = append $result (add $start $i | int) -}}
  {{- end -}}
{{- else -}}
  {{- $result = append $result ($portPart | trim | int) -}}
{{- end -}}
{{- dict "ports" $result | toJson -}}
{{- end -}}

{{/*
Normalize a TCP port list into expanded individual port entries for K8s resources.
Handles integers, strings (with ranges), and map entries (with addr ranges).
Input: the .tcp array from values
Output: JSON {"entries": [{"port": 9100, "nodePort": ""}, ...]}
*/}}
{{- define "gateway.normalizedTcpPorts" -}}
{{- $result := list -}}
{{- range $item := . -}}
  {{- $addrStr := "" -}}
  {{- $nodePort := "" -}}
  {{- if kindIs "map" $item -}}
    {{- $addrStr = $item.addr | toString -}}
    {{- if hasKey $item "nodePort" -}}
      {{- $nodePort = $item.nodePort | toString -}}
    {{- end -}}
  {{- else -}}
    {{- $addrStr = $item | toString -}}
  {{- end -}}
  {{- $portPart := splitList ":" $addrStr | last -}}
  {{- if or (contains "," $addrStr) (contains "-" $portPart) -}}
    {{- $expanded := include "gateway.expandPorts" $addrStr | fromJson -}}
    {{- range $port := $expanded.ports -}}
      {{- $result = append $result (dict "port" $port "nodePort" "") -}}
    {{- end -}}
  {{- else -}}
    {{- $result = append $result (dict "port" ($portPart | int) "nodePort" $nodePort) -}}
  {{- end -}}
{{- end -}}
{{- dict "entries" $result | toJson -}}
{{- end -}}

{{/*
Normalize a UDP port list into expanded individual port entries for K8s resources.
Input: the .udp array from values
Output: JSON {"entries": [{"port": 9200, "nodePort": ""}, ...]}
*/}}
{{- define "gateway.normalizedUdpPorts" -}}
{{- $result := list -}}
{{- range $item := . -}}
  {{- $addrStr := "" -}}
  {{- $nodePort := "" -}}
  {{- if kindIs "map" $item -}}
    {{- $addrStr = $item.addr | toString -}}
    {{- if hasKey $item "nodePort" -}}
      {{- $nodePort = $item.nodePort | toString -}}
    {{- end -}}
  {{- else -}}
    {{- $addrStr = $item | toString -}}
  {{- end -}}
  {{- $portPart := splitList ":" $addrStr | last -}}
  {{- if or (contains "," $addrStr) (contains "-" $portPart) -}}
    {{- $expanded := include "gateway.expandPorts" $addrStr | fromJson -}}
    {{- range $port := $expanded.ports -}}
      {{- $result = append $result (dict "port" $port "nodePort" "") -}}
    {{- end -}}
  {{- else -}}
    {{- $result = append $result (dict "port" ($portPart | int) "nodePort" $nodePort) -}}
  {{- end -}}
{{- end -}}
{{- dict "entries" $result | toJson -}}
{{- end -}}

{{/*
Build the value of `apisix.ssl.ssl_trusted_certificate` — the gateway's outbound
trust store, used to verify external services the gateway dials (etcd/Control
Plane, openid-connect, loggers, ...). It is independent of the inbound HTTPS
listener (gateway.tls.enabled). Starts from the system CA bundle (`system`),
then appends the Control Plane CA (gateway.tls.existingCASecret) and every entry
in gateway.tls.additionalTrustedCAs, matching the mount paths rendered in
_pod.tpl. Returns an empty string when no CA is configured, so the caller can
omit the key entirely.
*/}}
{{- define "gateway.sslTrustedCertificate" -}}
{{- $paths := list -}}
{{- if .Values.gateway.tls.existingCASecret -}}
{{- $paths = append $paths (printf "/usr/local/apisix/conf/ssl/%s" .Values.gateway.tls.certCAFilename) -}}
{{- end -}}
{{- range $i, $ca := .Values.gateway.tls.additionalTrustedCAs -}}
{{- $paths = append $paths (printf "/usr/local/apisix/conf/ssl/additional-ca-%d/%s" $i $ca.filename) -}}
{{- end -}}
{{- if $paths -}}
{{- printf "system,%s" (join "," $paths) -}}
{{- end -}}
{{- end -}}
