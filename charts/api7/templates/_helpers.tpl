{{/*
Expand the name of the chart.
*/}}
{{- define "api7ee3.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "api7ee3.fullname" -}}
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
{{- define "api7ee3.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "api7ee3.labels" -}}
helm.sh/chart: {{ include "api7ee3.chart" . }}
{{ include "api7ee3.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "api7ee3.selectorLabels" -}}
app.kubernetes.io/name: {{ include "api7ee3.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "api7ee3.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "api7ee3.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Renders a value that contains template.
Usage:
{{ include "api7ee3.tplvalues.render" (dict "value" .Values.path.to.the.Value "context" $) }}
*/}}
{{- define "api7ee3.tplvalues.render" -}}
    {{- if typeIs "string" .value }}
        {{- tpl .value .context }}
    {{- else}}
        {{- tpl (.value | toYaml) .context }}
    {{- end}}
{{- end -}}

{{/*
Secret name holding the initial root admin password.
*/}}
{{- define "api7ee3.adminInitialPasswordSecretName" -}}
{{- $cfg := .Values.dashboard.adminInitialPassword | default dict -}}
{{- if $cfg.existingSecret -}}
{{- $cfg.existingSecret -}}
{{- else -}}
{{- printf "%s-admin-initial-password" (include "api7ee3.fullname" .) | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{/*
Secret key holding the initial root admin password.
*/}}
{{- define "api7ee3.adminInitialPasswordSecretKey" -}}
{{- $cfg := .Values.dashboard.adminInitialPassword | default dict -}}
{{- default "password" $cfg.existingSecretKey -}}
{{- end -}}

{{/*
Non-empty ("true") when dashboard.extraEnvVars already defines API7_ADMIN_INITIAL_PASSWORD.
*/}}
{{- define "api7ee3.hasAdminInitialPasswordExtraEnv" -}}
{{- $found := false -}}
{{- if .Values.dashboard.extraEnvVars -}}
{{- $rendered := include "api7ee3.tplvalues.render" (dict "value" .Values.dashboard.extraEnvVars "context" $) -}}
{{- range (fromYamlArray $rendered) -}}
{{- if and (kindIs "map" .) (eq (index . "name") "API7_ADMIN_INITIAL_PASSWORD") -}}
{{- $found = true -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- if $found }}true{{ end -}}
{{- end -}}

{{/*
Non-empty ("true") when a component's extraEnvVars already defines API7_ENCRYPTION_KEYRING.
*/}}
{{- define "api7ee3.hasEncryptionKeyringExtraEnv" -}}
{{- $found := false -}}
{{- if .extraEnvVars -}}
{{- $rendered := include "api7ee3.tplvalues.render" (dict "value" .extraEnvVars "context" .context) -}}
{{- range (fromYamlArray $rendered) -}}
{{- if and (kindIs "map" .) (eq (index . "name") "API7_ENCRYPTION_KEYRING") -}}
{{- $found = true -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- if $found }}true{{ end -}}
{{- end -}}

{{/*
Inject API7_ENCRYPTION_KEYRING from a pre-existing Secret when encryption.existingSecret is configured
and the component's extraEnvVars does not already define API7_ENCRYPTION_KEYRING.
Usage: include "api7ee3.encryptionKeyringEnv" (dict "context" $ "extraEnvVars" .Values.<component>.extraEnvVars)
*/}}
{{- define "api7ee3.encryptionKeyringEnv" -}}
{{- $ctx := .context -}}
{{- $cfg := $ctx.Values.encryption | default dict -}}
{{- if and $cfg.existingSecret (not (include "api7ee3.hasEncryptionKeyringExtraEnv" .)) -}}
- name: API7_ENCRYPTION_KEYRING
  valueFrom:
    secretKeyRef:
      name: {{ $cfg.existingSecret | quote }}
      key: {{ default "keyring" $cfg.existingSecretKey | quote }}
{{- end -}}
{{- end -}}
