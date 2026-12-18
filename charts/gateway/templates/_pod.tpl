{{- define "apisix.podTemplate" -}}
{{- $global := . -}}
metadata:
  annotations:
    checksum/config: {{ include (print $.Template.BasePath "/configmap.yaml") . | sha256sum }}
    {{- /* restarts the pods when an upgrade generates a key, so that no pod keeps
         a key the Secret no longer holds; left out without cluster access, where
         every render generates new keys */}}
    {{- if and (include "apisix.admin.credentials.generated" .) (include "apisix.lookupAvailable" .) }}
    checksum/admin-credentials: {{ include "apisix.admin.credentials.generatedData" . | sha256sum }}
    {{- end }}
    {{- if .Values.apisix.podAnnotations }}
    {{- range $key, $value := $.Values.apisix.podAnnotations }}
    {{ $key }}: {{ $value | quote }}
    {{- end }}
    {{- end }}
  labels:
    {{- include "apisix.selectorLabels" . | nindent 4 }}
    {{- if .Values.apisix.podLabels }}
    {{- range $key, $value := $.Values.apisix.podLabels }}
    {{ $key }}: {{ $value | quote }}
    {{- end }}
    {{- end }}
spec:
  {{- with .Values.global.imagePullSecrets }}
  imagePullSecrets:
    {{- range $.Values.global.imagePullSecrets }}
    - name: {{ . }}
    {{- end }}
  {{- end }}
  serviceAccountName: {{ include "apisix.serviceAccountName" . }}
  {{- with .Values.apisix.podSecurityContext }}
  securityContext: 
    {{- . | toYaml | nindent 4 }}
  {{- end }}
  terminationGracePeriodSeconds: {{ .Values.apisix.terminationGracePeriodSeconds }}
  {{- with .Values.apisix.priorityClassName }}
  priorityClassName: {{ . }}
  {{- end }}
  containers:
    - name: {{ .Chart.Name }}
      {{- with .Values.apisix.securityContext }}
      securityContext:
        {{- . | toYaml | nindent 8 }}
      {{- end }}
      image: "{{ .Values.apisix.image.repository }}:{{ default .Chart.AppVersion .Values.apisix.image.tag }}"
      imagePullPolicy: {{ .Values.apisix.image.pullPolicy }}
      env:
      {{- if .Values.apisix.timezone }}
        - name: TZ
          value: {{ .Values.apisix.timezone }}
      {{- end }}
      {{- if .Values.apisix.extraEnvVars }}
      {{- include "apisix.tplvalues.render" (dict "value" .Values.apisix.extraEnvVars "context" $) | nindent 8 }}
      {{- end }}

      {{- if .Values.admin.credentials.secretName }}
        - name: APISIX_ADMIN_KEY
          valueFrom:
            secretKeyRef:
              name: {{ .Values.admin.credentials.secretName }}
              key: admin
        - name: APISIX_VIEWER_KEY
          valueFrom:
            secretKeyRef:
              name: {{ .Values.admin.credentials.secretName }}
              key: viewer
      {{- else if include "apisix.admin.credentials.generated" . }}
      {{- if eq (include "apisix.admin.credentials.source" (dict "role" "admin" "context" $)) "generated" }}
        - name: APISIX_ADMIN_KEY
          valueFrom:
            secretKeyRef:
              name: {{ include "apisix.admin.credentials.generatedSecretName" . }}
              key: admin
      {{- end }}
      {{- if eq (include "apisix.admin.credentials.source" (dict "role" "viewer" "context" $)) "generated" }}
        - name: APISIX_VIEWER_KEY
          valueFrom:
            secretKeyRef:
              name: {{ include "apisix.admin.credentials.generatedSecretName" . }}
              key: viewer
      {{- end }}
      {{- end }}
      envFrom:
        {{- if .Values.apisix.extraEnvVarsCM }}
        - configMapRef:
            name: {{ include "apisix.tplvalues.render" (dict "value" .Values.apisix.extraEnvVarsCM "context" $) }}
        {{- end }}
        {{- if .Values.apisix.extraEnvVarsSecret }}
        - secretRef:
            name: {{ include "apisix.tplvalues.render" (dict "value" .Values.apisix.extraEnvVarsSecret "context" $) }}
        {{- end }}

      ports:
        - name: http
          containerPort: {{ .Values.gateway.http.containerPort }}
          protocol: TCP
          {{- if and .Values.apisix.hostNetwork .Values.gateway.http.ip }}
          hostIP: {{ .Values.gateway.http.ip }}
          {{- end }}
          {{- if .Values.gateway.http.hostPort }}
          hostPort: {{ .Values.gateway.http.hostPort }}
          {{- end }}
        {{- range .Values.gateway.http.additionalContainerPorts }}
        - name: http-{{ .port | toString }}
          containerPort: {{ .port }}
          protocol: TCP
          {{- if and $global.Values.apisix.hostNetwork .ip }}
          hostIP: {{ .ip }}
          {{- end }}
          {{- if .hostPort }}
          hostPort: {{ .hostPort }}
          {{- end }}
        {{- end }}
        - name: tls
          containerPort: {{ .Values.gateway.tls.containerPort }}
          protocol: TCP
          {{- if and .Values.apisix.hostNetwork .Values.gateway.tls.ip }}
          hostIP: {{ .Values.gateway.tls.ip }}
          {{- end }}
          {{- if .Values.gateway.tls.hostPort }}
          hostPort: {{ .Values.gateway.tls.hostPort }}
          {{- end }}
        {{- range .Values.gateway.tls.additionalContainerPorts }}
        - name: tls-{{ .port | toString }}
          containerPort: {{ .port }}
          {{- if and $global.Values.apisix.hostNetwork .ip }}
          hostIP: {{ .ip }}
          {{- end }}
          {{- if .hostPort }}
          hostPort: {{ .hostPort }}
          {{- end }}
          protocol: TCP
        {{- end }}
        {{- if .Values.admin.enabled }}
        - name: admin
          containerPort: {{ .Values.admin.port }}
          protocol: TCP
        {{- end }}
        {{- if .Values.serviceMonitor.enabled }}
        - name: prometheus
          containerPort: {{ .Values.serviceMonitor.containerPort }}
          protocol: TCP
        {{- end }}
        {{- if .Values.api7ee.status_endpoint.enabled }}
        - name: status
          containerPort: {{ .Values.api7ee.status_endpoint.port }}
          {{- if and .Values.apisix.hostNetwork .Values.api7ee.status_endpoint.ip }}
          hostIP: {{ .Values.api7ee.status_endpoint.ip }}
          {{- end }}
          protocol: TCP
        {{- end }}
        {{- if and .Values.gateway.stream.enabled (or (gt (len .Values.gateway.stream.tcp) 0) (gt (len .Values.gateway.stream.udp) 0)) }}
        {{- if (gt (len .Values.gateway.stream.tcp) 0) }}
        {{- $normalized := include "gateway.normalizedTcpPorts" .Values.gateway.stream.tcp | fromJson }}
        {{- range $index, $entry := $normalized.entries }}
        - name: proxy-tcp-{{ $index | toString }}
          containerPort: {{ $entry.port | int }}
          protocol: TCP
        {{- end }}
        {{- end }}
        {{- if (gt (len .Values.gateway.stream.udp) 0) }}
        {{- $normalized := include "gateway.normalizedUdpPorts" .Values.gateway.stream.udp | fromJson }}
        {{- range $index, $entry := $normalized.entries }}
        - name: proxy-udp-{{ $index | toString }}
          containerPort: {{ $entry.port | int }}
          protocol: UDP
        {{- end }}
        {{- end }}
        {{- end }}
      {{- if and .Values.deployment.fallback_cp.mode (eq .Values.deployment.fallback_cp.mode "write") }}
      {{- /* Disable probes when fallback_cp mode is set to write */ -}}
      {{- else }}
      {{- if .Values.gateway.readinessProbe }}
      readinessProbe:
      {{- toYaml .Values.gateway.readinessProbe | nindent 8 }}
      {{- else }}
      readinessProbe:
        failureThreshold: 6
        initialDelaySeconds: 10
        periodSeconds: 10
        successThreshold: 1
        tcpSocket:
          port: {{ .Values.gateway.http.containerPort }}
        timeoutSeconds: 1
      {{- end }}
      {{- if .Values.gateway.livenessProbe }}
      livenessProbe:
      {{- toYaml .Values.gateway.livenessProbe | nindent 8 }}
      {{- end }}
      {{- end }}
      {{- if gt (int .Values.apisix.preStopSleepSeconds) 0 }}
      lifecycle:
        preStop:
          exec:
            command:
              - /bin/sh
              - -c
              - "sleep {{ .Values.apisix.preStopSleepSeconds }}"
      {{- end }}
      volumeMounts:
      {{- if .Values.apisix.setIDFromPodUID }}
        - mountPath: /usr/local/apisix/conf/apisix.uid
          name: id
          subPath: apisix.uid
      {{- end }}
        - mountPath: /usr/local/apisix/conf/config.yaml
          name: apisix-config
          subPath: config.yaml
      {{- if .Values.gateway.tls.existingCASecret }}
        - mountPath: /usr/local/apisix/conf/ssl/{{ .Values.gateway.tls.certCAFilename }}
          name: ssl
          subPath: {{ .Values.gateway.tls.certCAFilename }}
      {{- end }}
      {{- range $i, $ca := .Values.gateway.tls.additionalTrustedCAs }}
        - mountPath: /usr/local/apisix/conf/ssl/additional-ca-{{ $i }}
          name: additional-ca-{{ $i }}
          readOnly: true
      {{- end }}

      {{- if .Values.etcd.auth.tls.enabled }}
        - mountPath: /etcd-ssl
          name: etcd-ssl
      {{- end }}
      {{- if .Values.extraVolumeMounts }}
      {{- toYaml .Values.extraVolumeMounts | nindent 8 }}
      {{- end }}
      resources:
      {{- toYaml .Values.apisix.resources | nindent 8 }}
    {{- if .Values.soapProxy.enabled }}
    - name: soap-proxy
      image: {{ .Values.soapProxy.image.repository }}:{{ .Values.soapProxy.image.tag }}
      imagePullPolicy: {{ .Values.soapProxy.image.pullPolicy }}
      ports:
      - containerPort: 5000
        name: http
        protocol: TCP
      readinessProbe:
        failureThreshold: 6
        initialDelaySeconds: 5
        periodSeconds: 5
        successThreshold: 1
        timeoutSeconds: 1
        httpGet:
          path: /_healthz
          port: http
          scheme: HTTP
      livenessProbe:
        failureThreshold: 6
        initialDelaySeconds: 5
        periodSeconds: 5
        successThreshold: 1
        timeoutSeconds: 1
        httpGet:
          path: /_healthz
          port: http
          scheme: HTTP
    {{- end }}
    {{- if .Values.openapiToMcp.enabled }}
    {{- $mcpAttr := (index .Values.pluginAttrs "openapi-to-mcp" | default dict) -}}
    {{- $pluginMcpPort := (index $mcpAttr "port" | default 3000 | int) -}}
    {{- if ne $pluginMcpPort (int .Values.openapiToMcp.port) -}}
    {{- fail (printf "openapiToMcp.port (%v) must match pluginAttrs.openapi-to-mcp.port (%v; default 3000)" .Values.openapiToMcp.port $pluginMcpPort) -}}
    {{- end }}
    - name: openapi-to-mcp
      image: {{ .Values.openapiToMcp.image.repository }}:{{ .Values.openapiToMcp.image.tag }}
      imagePullPolicy: {{ .Values.openapiToMcp.image.pullPolicy }}
      env:
      - name: SSE_PORT
        value: {{ .Values.openapiToMcp.port | quote }}
      {{- if .Values.openapiToMcp.extraEnvVars }}
      {{- include "apisix.tplvalues.render" (dict "value" .Values.openapiToMcp.extraEnvVars "context" $) | nindent 6 }}
      {{- end }}
      ports:
      - containerPort: {{ .Values.openapiToMcp.port }}
        name: http
        protocol: TCP
      readinessProbe:
        httpGet:
          path: /health
          port: {{ .Values.openapiToMcp.port }}
        failureThreshold: 6
        initialDelaySeconds: 5
        periodSeconds: 5
        successThreshold: 1
        timeoutSeconds: 3
      livenessProbe:
        httpGet:
          path: /health
          port: {{ .Values.openapiToMcp.port }}
        failureThreshold: 6
        initialDelaySeconds: 10
        periodSeconds: 10
        successThreshold: 1
        timeoutSeconds: 3
      resources:
      {{- toYaml .Values.openapiToMcp.resources | nindent 8 }}
    {{- end }}
  {{- if .Values.apisix.hostNetwork }}
  hostNetwork: true
  dnsPolicy: ClusterFirstWithHostNet
  {{- end }}
  hostNetwork: {{ .Values.apisix.hostNetwork }}
  {{- with .Values.apisix.dnsConfig }}
  dnsConfig:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  initContainers:
    {{- if .Values.etcd.enabled }}
    - name: wait-etcd
      image: {{ .Values.initContainer.image }}:{{ .Values.initContainer.tag }}
      {{- if .Values.etcd.fullnameOverride }}
      command: ['sh', '-c', "until nc -z {{ .Values.etcd.fullnameOverride }} {{ .Values.etcd.service.port }}; do echo waiting for etcd `date`; sleep 2; done;"]
      {{ else }}
      command: ['sh', '-c', "until nc -z {{ .Release.Name }}-etcd.{{ .Release.Namespace }}.svc.{{ .Values.etcd.clusterDomain }} {{ .Values.etcd.service.port }}; do echo waiting for etcd `date`; sleep 2; done;"]
      {{- end }}
    {{- end }}
    {{- if .Values.extraInitContainers }}
    {{- toYaml .Values.extraInitContainers | nindent 4 }}
    {{- end }}
  volumes:
    - configMap:
        name: {{ include "apisix.fullname" . }}
      name: apisix-config
    {{- if .Values.gateway.tls.existingCASecret }}
    - secret:
        secretName: {{ .Values.gateway.tls.existingCASecret | quote }}
      name: ssl
    {{- end }}
    {{- range $i, $ca := .Values.gateway.tls.additionalTrustedCAs }}
    - secret:
        secretName: {{ $ca.secretName | quote }}
        items:
          - key: {{ $ca.filename | quote }}
            path: {{ $ca.filename | quote }}
      name: additional-ca-{{ $i }}
    {{- end }}
    {{- if .Values.etcd.auth.tls.enabled }}
    - secret:
        secretName: {{ .Values.etcd.auth.tls.existingSecret | quote }}
      name: etcd-ssl
    {{- end }}
    {{- if .Values.apisix.setIDFromPodUID }}
    - downwardAPI:
        items:
          - path: "apisix.uid"
            fieldRef:
              fieldPath: metadata.uid
      name: id
    {{- end }}
    {{- if .Values.extraVolumes }}
    {{- toYaml .Values.extraVolumes | nindent 4 }}
    {{- end }}
  {{- with .Values.apisix.nodeSelector }}
  nodeSelector:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with .Values.apisix.affinity }}
  affinity:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with .Values.apisix.tolerations }}
  tolerations:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  {{- with .Values.apisix.topologySpreadConstraints }}
  topologySpreadConstraints:
    {{- tpl (. | toYaml) $ | nindent 4 }}
  {{- end }}
{{- end -}}
