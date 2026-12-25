{{/*
Expand the name of the chart.
*/}}
{{- define "aisix-cp.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "aisix-cp.fullname" -}}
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
{{- define "aisix-cp.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "aisix-cp.labels" -}}
helm.sh/chart: {{ include "aisix-cp.chart" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: aisix-cp
{{- end }}

{{/*
Selector labels for a component.
Usage: {{ include "aisix-cp.selectorLabels" (dict "root" . "component" "api") }}
*/}}
{{- define "aisix-cp.selectorLabels" -}}
app.kubernetes.io/name: {{ include "aisix-cp.name" .root }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/component: {{ .component }}
{{- end }}

{{/*
PostgreSQL host — uses builtin subchart service name or external host.
*/}}
{{- define "aisix-cp.pgHost" -}}
{{- if .Values.postgresql.builtin }}
{{- if .Values.postgresql.fullnameOverride }}
{{- .Values.postgresql.fullnameOverride }}
{{- else }}
{{- printf "%s-postgresql" .Release.Name }}
{{- end }}
{{- else }}
{{- required "externalDatabase.host is required when postgresql.builtin is false" .Values.externalDatabase.host }}
{{- end }}
{{- end }}

{{/*
PostgreSQL port.
*/}}
{{- define "aisix-cp.pgPort" -}}
{{- if .Values.postgresql.builtin }}
{{- .Values.postgresql.primary.service.ports.postgresql }}
{{- else }}
{{- .Values.externalDatabase.port }}
{{- end }}
{{- end }}

{{/*
PostgreSQL username.
*/}}
{{- define "aisix-cp.pgUser" -}}
{{- if .Values.postgresql.builtin }}
{{- if .Values.postgresql.auth.usePostgresUserForAppConnections }}
{{- "postgres" }}
{{- else }}
{{- .Values.postgresql.auth.username }}
{{- end }}
{{- else }}
{{- .Values.externalDatabase.username }}
{{- end }}
{{- end }}

{{/*
PostgreSQL database name.
*/}}
{{- define "aisix-cp.pgDatabase" -}}
{{- if .Values.postgresql.builtin }}
{{- .Values.postgresql.auth.database }}
{{- else }}
{{- .Values.externalDatabase.database }}
{{- end }}
{{- end }}

{{/*
PostgreSQL SSL mode.
*/}}
{{- define "aisix-cp.pgSSLMode" -}}
{{- if .Values.postgresql.builtin }}
{{- "disable" }}
{{- else }}
{{- .Values.externalDatabase.sslmode | default "disable" }}
{{- end }}
{{- end }}

{{/*
Database URL WITHOUT its password, for the rendered config files. The
password never enters a ConfigMap: each binary reads it from its
*_DATABASE_PASSWORD env var (wired from the database Secret) and splices it
into this DSN at startup.
*/}}
{{- define "aisix-cp.databaseURL" -}}
postgres://{{ include "aisix-cp.pgUser" . }}@{{ include "aisix-cp.pgHost" . }}:{{ include "aisix-cp.pgPort" . }}/{{ include "aisix-cp.pgDatabase" . }}?sslmode={{ include "aisix-cp.pgSSLMode" . }}
{{- end }}

{{/*
Serving database URL for two-DSN mode: same host/port/db, but connecting
as the non-superuser cp_api_app role. No password, as above.
*/}}
{{- define "aisix-cp.servingDatabaseURL" -}}
postgres://cp_api_app@{{ include "aisix-cp.pgHost" . }}:{{ include "aisix-cp.pgPort" . }}/{{ include "aisix-cp.pgDatabase" . }}?sslmode={{ include "aisix-cp.pgSSLMode" . }}
{{- end }}

{{/*
Where each component's rendered config file is mounted. Not under
/etc/aisix, which in the cp-api image holds the baked pricing snapshot.
*/}}
{{- define "aisix-cp.configDir" -}}
/etc/aisix-cp
{{- end }}

{{/*
Where the external database's CA bundle (externalDatabase.sslRootCert) is
mounted.
*/}}
{{- define "aisix-cp.databaseCADir" -}}
/etc/aisix-cp-database-ca
{{- end }}

{{/*
The CA bundle's path inside the pod, or empty when none is configured. `dig`
because values from a chart that predates the key (`helm upgrade
--reuse-values`) lack it.
*/}}
{{- define "aisix-cp.databaseSSLRootCert" -}}
{{- if and (not .Values.postgresql.builtin) (dig "sslRootCert" "existingSecret" "" .Values.externalDatabase) -}}
{{ include "aisix-cp.databaseCADir" . }}/ca.crt
{{- end }}
{{- end }}

{{/*
The CA bundle's volumeMount and volume, for the cp-api and dp-manager pods.
*/}}
{{- define "aisix-cp.databaseCAVolumeMount" -}}
{{- if include "aisix-cp.databaseSSLRootCert" . }}
- name: database-ca
  mountPath: {{ include "aisix-cp.databaseCADir" . }}
  readOnly: true
{{- end }}
{{- end }}

{{- define "aisix-cp.databaseCAVolume" -}}
{{- if include "aisix-cp.databaseSSLRootCert" . }}
- name: database-ca
  secret:
    secretName: {{ .Values.externalDatabase.sslRootCert.existingSecret }}
    items:
      - key: {{ .Values.externalDatabase.sslRootCert.key | default "ca.crt" }}
        path: ca.crt
{{- end }}
{{- end }}

{{/*
The Secret and key holding the current master key: secrets.existingSecret
when set, else the chart's own Secret.
*/}}
{{- define "aisix-cp.masterKeySecretName" -}}
{{- .Values.secrets.existingSecret | default (include "aisix-cp.secretName" .) }}
{{- end }}

{{- define "aisix-cp.masterKeySecretKey" -}}
{{- if .Values.secrets.existingSecret }}
{{- .Values.secrets.existingSecretKey | default "master-key" }}
{{- else }}
{{- "master-key" }}
{{- end }}
{{- end }}

{{/*
Validated retired master keys as a list of dicts: id (the MasterKeyID),
envSuffix (the id as a RETIRED_* env-var suffix — ":" becomes "_", which the
binaries translate back), secretKey (the key in the Secret the pods read)
and value (the inline key, rendered into the chart Secret; empty with
secrets.existingSecret, whose secrets.existingSecretRetiredKeys name keys in
that Secret instead).
*/}}
{{- define "aisix-cp.retiredMasterKeys" -}}
{{- $existing := .Values.secrets.existingSecret }}
{{- if and $existing .Values.secrets.retiredMasterKeys }}
{{- fail "secrets.retiredMasterKeys cannot be combined with secrets.existingSecret: put the retired keys in that Secret and map their ids to its keys in secrets.existingSecretRetiredKeys" }}
{{- end }}
{{- if and (not $existing) .Values.secrets.existingSecretRetiredKeys }}
{{- fail "secrets.existingSecretRetiredKeys needs secrets.existingSecret: set secrets.existingSecret to the Secret that holds these keys, or put the base64 keys themselves in secrets.retiredMasterKeys" }}
{{- end }}
{{- $field := ternary "existingSecretRetiredKeys" "retiredMasterKeys" (not (empty $existing)) }}
{{- $out := list }}
{{- $currentID := .Values.secrets.masterKeyID | default "env:default" | toString }}
{{- range $id, $value := (get .Values.secrets $field | default dict) }}
{{- if not (regexMatch "^[a-z0-9:-]+$" $id) }}
{{- fail (printf "secrets.%s: %q is not a master key id — ids use lowercase letters, digits, \":\" and \"-\" (e.g. env:2026-q1)" $field $id) }}
{{- end }}
{{- if not $value }}
{{- if $existing }}
{{- fail (printf "secrets.existingSecretRetiredKeys.%s is empty: set the key in %s that holds the base64 key it used, or remove the entry" $id $existing) }}
{{- else }}
{{- fail (printf "secrets.retiredMasterKeys.%s is empty: set the base64 key it used, or remove the entry" $id) }}
{{- end }}
{{- end }}
{{- $suffix := replace ":" "_" $id }}
{{- if eq $id $currentID }}
{{- /* The binaries refuse to start on this, unless the component's
       extraEnvVars take the current id or this entry from elsewhere. */}}
{{- range $prefix, $extra := dict "AISIX_CLOUD" $.Values.api.extraEnvVars "AISIX_DPMGR" $.Values.dpm.extraEnvVars }}
{{- $overridden := false }}
{{- range $extra }}
{{- if has .name (list (printf "%s_MASTER_KEY_ID" $prefix) (printf "%s_CONFIG_FILE" $prefix) (printf "%s_MASTER_KEY_RETIRED_%s" $prefix $suffix)) }}
{{- $overridden = true }}
{{- end }}
{{- end }}
{{- if not $overridden }}
{{- fail (printf "secrets.%s.%s has the same id as the current master key (secrets.masterKeyID), and an id cannot be both current and retired: if the entry holds the same key as the current one, remove it; if it holds a different key, keep it and set secrets.masterKeyID to the current key's own id" $field $id) }}
{{- end }}
{{- end }}
{{- end }}
{{- if $existing }}
{{- $out = append $out (dict "id" $id "envSuffix" $suffix "secretKey" $value "value" "") }}
{{- else }}
{{- $out = append $out (dict "id" $id "envSuffix" $suffix "secretKey" (printf "retired-master-key-%s" $suffix) "value" $value) }}
{{- end }}
{{- end }}
{{- toJson $out }}
{{- end }}

{{/*
Name of the Secret holding the cp_api_app serving-role password.
*/}}
{{- define "aisix-cp.servingPasswordSecretName" -}}
{{- if .Values.twoDSN.existingSecret }}
{{- .Values.twoDSN.existingSecret }}
{{- else }}
{{- include "aisix-cp.secretName" . }}
{{- end }}
{{- end }}

{{/*
Secret key holding the cp_api_app serving-role password.
*/}}
{{- define "aisix-cp.servingPasswordSecretKey" -}}
{{- if .Values.twoDSN.existingSecret }}
{{- .Values.twoDSN.existingSecretKey | default "serving-password" }}
{{- else }}
{{- "serving-password" }}
{{- end }}
{{- end }}

{{/*
Secret name for aisix-cp secrets.
*/}}
{{- define "aisix-cp.secretName" -}}
{{ include "aisix-cp.fullname" . }}-secrets
{{- end }}

{{/*
Name of the Secret containing the PostgreSQL password.
*/}}
{{- define "aisix-cp.pgSecretName" -}}
{{- if .Values.postgresql.builtin }}
{{- if .Values.postgresql.auth.existingSecret }}
{{- .Values.postgresql.auth.existingSecret }}
{{- else if .Values.postgresql.fullnameOverride }}
{{- .Values.postgresql.fullnameOverride }}
{{- else }}
{{- printf "%s-postgresql" .Release.Name }}
{{- end }}
{{- else if .Values.externalDatabase.existingSecret }}
{{- .Values.externalDatabase.existingSecret }}
{{- else }}
{{- printf "%s-external-db" (include "aisix-cp.fullname" .) }}
{{- end }}
{{- end }}

{{/*
Secret key containing the PostgreSQL password for application connections.
*/}}
{{- define "aisix-cp.pgPasswordSecretKey" -}}
{{- if and .Values.postgresql.builtin .Values.postgresql.auth.usePostgresUserForAppConnections }}
{{- "postgres-password" }}
{{- else }}
{{- "password" }}
{{- end }}
{{- end }}

{{/*
ServiceAccount name.
*/}}
{{- define "aisix-cp.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "aisix-cp.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Image pull secrets from global config.
*/}}
{{/*
The tag suffix of the cp-api and dp-manager images: "-fips" selects their
FIPS 140-3 builds. dig, for an upgrade with --reuse-values.
*/}}
{{- define "aisix-cp.imageVariant" -}}
{{- if dig "fips" false .Values.global }}-fips{{ end }}
{{- end }}

{{/*
An image reference from (dict "image" <repository/tag values> "root" $): the
variant goes after the tag and before a pinned "@sha256:..." digest, which
with global.fips must be the -fips image's digest.
*/}}
{{- define "aisix-cp.image" -}}
{{- $tag := toString (.image.tag | default .root.Chart.AppVersion) -}}
{{- $digest := "" -}}
{{- if contains "@" $tag -}}
{{- $digest = printf "@%s" (index (splitList "@" $tag) 1) -}}
{{- $tag = index (splitList "@" $tag) 0 -}}
{{- end -}}
{{ .image.repository }}:{{ $tag }}{{ include "aisix-cp.imageVariant" .root }}{{ $digest }}
{{- end }}

{{- define "aisix-cp.imagePullSecrets" -}}
{{- with .Values.global.imagePullSecrets }}
imagePullSecrets:
  {{- toYaml . | nindent 2 }}
{{- end }}
{{- end }}

{{/*
Init container that blocks until PostgreSQL accepts connections.
Reuses the same PG image shipped by the chart so no extra pull is needed.
*/}}
{{- define "aisix-cp.pgWaitInitContainer" -}}
- name: wait-for-pg
  image: "{{ .Values.postgresql.image.registry }}/{{ .Values.postgresql.image.repository }}:{{ .Values.postgresql.image.tag }}"
  imagePullPolicy: IfNotPresent
  securityContext:
    allowPrivilegeEscalation: false
    capabilities:
      drop:
        - ALL
  env:
    - name: PGPASSWORD
      valueFrom:
        secretKeyRef:
          name: {{ include "aisix-cp.pgSecretName" . }}
          key: {{ include "aisix-cp.pgPasswordSecretKey" . }}
  command:
    - sh
    - -c
    - |
      until pg_isready -h {{ include "aisix-cp.pgHost" . }} -p {{ include "aisix-cp.pgPort" . }} -U {{ include "aisix-cp.pgUser" . }}; do
        echo "waiting for postgresql..."
        sleep 2
      done
{{- end }}

{{/*
The deployment mode cp-api will run in, for choosing what the chart
generates: an AISIX_CLOUD_DEPLOYMENT_MODE entry in api.extraEnvVars
overrides api.deploymentMode, and an empty one means cp-api's default. A
valueFrom entry cannot be read at render time, so api.deploymentMode
stands. Nothing is refused here: cp-api checks the mode at startup.
*/}}
{{- define "aisix-cp.effectiveDeploymentMode" -}}
{{- $mode := .Values.api.deploymentMode | default "on-premises" -}}
{{- range .Values.api.extraEnvVars | default list -}}
{{- if eq .name "AISIX_CLOUD_DEPLOYMENT_MODE" -}}
{{- if .valueFrom -}}
{{- $mode = $.Values.api.deploymentMode | default "on-premises" -}}
{{- else -}}
{{- $mode = trim (toString (.value | default "")) | default "on-premises" -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- $mode -}}
{{- end }}

{{/*
Whether the chart's own Secret carries the first administrator's password
(key bootstrap-admin-password): the bootstrap is on, it is not read from
api.bootstrapAdmin.existingSecret, and either a password was given or the
chart generates one (on-premises only — a SaaS control plane ignores the
bootstrap).
*/}}
{{- define "aisix-cp.bootstrapAdminPasswordManaged" -}}
{{- $b := .Values.api.bootstrapAdmin | default dict -}}
{{- if and $b.email (not $b.existingSecret) (or $b.password (ne (include "aisix-cp.effectiveDeploymentMode" .) "saas")) -}}
true
{{- end -}}
{{- end }}

{{/*
The first administrator's password as the chart stores it: the one given,
else the one this release's Secret already holds (so helm upgrade keeps
it), else a new random one. `lookup` answers nothing under `helm template`
and GitOps renderers, which therefore generate a new one on every render —
those deployments set api.bootstrapAdmin.password or existingSecret.
*/}}
{{- define "aisix-cp.bootstrapAdminPassword" -}}
{{- $b := .Values.api.bootstrapAdmin | default dict -}}
{{- if $b.password -}}
{{- $b.password -}}
{{- else -}}
{{- $existing := lookup "v1" "Secret" .Release.Namespace (include "aisix-cp.secretName" .) -}}
{{- if and $existing $existing.data (hasKey $existing.data "bootstrap-admin-password") -}}
{{- index $existing.data "bootstrap-admin-password" | b64dec -}}
{{- else -}}
{{- randAlphaNum 24 -}}
{{- end -}}
{{- end -}}
{{- end }}

{{/*
Hash of the values in the Secrets this chart renders and the pods read at
boot (secret.yaml and external-db-secret.yaml), for the checksum/secret pod
annotation. Only `data` is hashed, so a chart version bump alone rolls
nothing. The
first administrator's password is left out: it is read once, when no
administrator exists yet, and a generated one differs on every render
where lookup answers nothing (helm template, GitOps), which would roll the
pods on every sync.
*/}}
{{- define "aisix-cp.secretChecksum" -}}
{{- $data := (include (print $.Template.BasePath "/secret.yaml") . | fromYaml).data | default dict -}}
{{- $_ := unset $data "bootstrap-admin-password" -}}
{{- $db := (include (print $.Template.BasePath "/external-db-secret.yaml") . | fromYaml).data | default dict -}}
{{- toYaml (list $data $db) | sha256sum -}}
{{- end }}
