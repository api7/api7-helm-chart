# api7ee3

![Version: 3.10.21](https://img.shields.io/badge/Version-3.10.21-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 3.10.13](https://img.shields.io/badge/AppVersion-3.10.13-informational?style=flat-square)

A Helm chart for Kubernetes

## Maintainers

| Name | Email | Url |
| ---- | ------ | --- |
| API7 | <support@api7.ai> | <https://api7.ai> |

## Requirements

| Repository | Name | Version |
|------------|------|---------|
| https://charts.bitnami.com/bitnami | postgresql | 12.12.10 |
| https://charts.bitnami.com/bitnami | prometheus | 0.5.1 |
| https://jaegertracing.github.io/helm-charts | jaeger | 4.4.7 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| affinity | object | `{}` |  |
| dashboard.adminInitialPassword.existingSecret | string | `""` | Name of a pre-existing Secret containing the initial root password. When set, the chart does not create a managed Secret. |
| dashboard.adminInitialPassword.existingSecretKey | string | `"password"` | Key in the Secret holding the initial root password. |
| dashboard.adminInitialPassword.value | string | `""` | Explicit initial password for the root `admin` account on first startup. Must be 12-128 characters and include uppercase, lowercase, digits, and special characters. Ignored when `existingSecret` is set or after the root account has already been created. |
| dashboard.extraEnvVars | list | `[]` |  |
| dashboard.extraInitContainers | list | `[]` |  |
| dashboard.extraVolumeMounts | list | `[]` |  |
| dashboard.extraVolumes | list | `[]` |  |
| dashboard.image.pullPolicy | string | `"Always"` |  |
| dashboard.image.repository | string | `"api7/api7-ee-3-integrated"` |  |
| dashboard.image.tag | string | `"3.10.13"` |  |
| dashboard.keyCertSecret | string | `""` |  |
| dashboard.livenessProbe.failureThreshold | int | `30` |  |
| dashboard.livenessProbe.initialDelaySeconds | int | `180` |  |
| dashboard.livenessProbe.periodSeconds | int | `10` |  |
| dashboard.livenessProbe.timeoutSeconds | int | `1` |  |
| dashboard.podLabels | object | `{}` |  |
| dashboard.readinessProbe.failureThreshold | int | `3` |  |
| dashboard.readinessProbe.initialDelaySeconds | int | `10` |  |
| dashboard.readinessProbe.periodSeconds | int | `3` |  |
| dashboard.readinessProbe.timeoutSeconds | int | `1` |  |
| dashboard.replicaCount | int | `1` |  |
| dashboard.topologySpreadConstraints | list | `[]` | Topology Spread Constraints for pod assignment https://kubernetes.io/docs/concepts/workloads/pods/pod-topology-spread-constraints/ The value is evaluated as a template |
| dashboard_configuration.audit.retention_days | int | `60` |  |
| dashboard_configuration.console.hybrid_mode | bool | `false` | hybrid_mode hides the license and core-quota UI, for deployments where the license is operated for the user rather than by them. |
| dashboard_configuration.console.sentry | object | `{"dsn":"","enabled":false,"release":""}` | sentry configures the console's browser error reporting. |
| dashboard_configuration.consumer_proxy.cache_failure_count | int | `512` |  |
| dashboard_configuration.consumer_proxy.cache_failure_ttl | int | `60` |  |
| dashboard_configuration.consumer_proxy.cache_success_count | int | `512` |  |
| dashboard_configuration.consumer_proxy.cache_success_ttl | int | `60` |  |
| dashboard_configuration.consumer_proxy.disable_max_consumers | int | `50000` |  |
| dashboard_configuration.consumer_proxy.enable | bool | `false` |  |
| dashboard_configuration.database.dsn | string | `"postgres://api7ee:changeme@api7-postgresql:5432/api7ee"` |  |
| dashboard_configuration.database.max_idle_time | string | `"30s"` |  |
| dashboard_configuration.database.max_lifetime | string | `"1h"` | Maximum lifetime of a pooled connection. Bounded by default so that connections pinned to a primary demoted by a failover are eventually retired; do not set it to 0 |
| dashboard_configuration.database.max_open_conns | int | `30` |  |
| dashboard_configuration.database.timeout | string | `"5s"` |  |
| dashboard_configuration.developer_proxy.cache_failure_count | int | `256` |  |
| dashboard_configuration.developer_proxy.cache_failure_ttl | int | `15` |  |
| dashboard_configuration.developer_proxy.cache_success_count | int | `256` |  |
| dashboard_configuration.developer_proxy.cache_success_ttl | int | `15` |  |
| dashboard_configuration.jaeger.addr | string | `"http://api7-jaeger:16686"` |  |
| dashboard_configuration.jaeger.timeout | string | `"30s"` |  |
| dashboard_configuration.log.access_log | string | `"stdout"` |  |
| dashboard_configuration.log.level | string | `"warn"` | Allowed values: `debug`, `info`, `warn`, `error` |
| dashboard_configuration.log.output | string | `"stderr"` |  |
| dashboard_configuration.prometheus.addr | string | `"http://api7-prometheus-server:9090"` |  |
| dashboard_configuration.prometheus.basic_auth.password | string | `""` |  |
| dashboard_configuration.prometheus.basic_auth.username | string | `""` |  |
| dashboard_configuration.prometheus.query_path_prefix | string | `""` |  |
| dashboard_configuration.prometheus.timeout | string | `"30s"` |  |
| dashboard_configuration.prometheus.tls.ca_file | string | `""` |  |
| dashboard_configuration.prometheus.tls.cert_file | string | `""` |  |
| dashboard_configuration.prometheus.tls.enable_client_cert | bool | `false` |  |
| dashboard_configuration.prometheus.tls.insecure_skip_verify | bool | `false` |  |
| dashboard_configuration.prometheus.tls.key_file | string | `""` |  |
| dashboard_configuration.prometheus.tls.server_name | string | `""` |  |
| dashboard_configuration.prometheus.whitelist[0] | string | `"/api/v1/query_range"` |  |
| dashboard_configuration.prometheus.whitelist[1] | string | `"/api/v1/query"` |  |
| dashboard_configuration.prometheus.whitelist[2] | string | `"/api/v1/format_query"` |  |
| dashboard_configuration.prometheus.whitelist[3] | string | `"/api/v1/series"` |  |
| dashboard_configuration.prometheus.whitelist[4] | string | `"/api/v1/labels"` |  |
| dashboard_configuration.security.content_security_policy | string | `"default-src 'self'; script-src 'self' 'unsafe-eval' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; object-src 'none'; base-uri 'self'; frame-ancestors 'self'"` |  |
| dashboard_configuration.security.ip_restriction.allow_list | list | `[]` | empty means allow all |
| dashboard_configuration.security.ip_restriction.deny_list | list | `[]` |  |
| dashboard_configuration.security.ip_restriction.message | string | `"Access denied"` |  |
| dashboard_configuration.security.ip_restriction.response_code | int | `403` |  |
| dashboard_configuration.security.ssrf_protection | object | `{"allow_list":[],"deny_list":[],"enable":false}` | ssrf_protection restricts the destinations the dashboard connects to when it requests a user-configured network endpoint (LDAP, OIDC, SAML and CAS login options, SMTP, alert and approval webhooks, Nacos and Consul service registries). Disabled by default so internal endpoints keep working; enable to block SSRF to internal, loopback and link-local addresses. Cloud instance metadata addresses are always blocked. |
| dashboard_configuration.security.ssrf_protection.allow_list | list | `[]` | CIDRs always permitted even if otherwise internal |
| dashboard_configuration.security.ssrf_protection.deny_list | list | `[]` | extra CIDRs to block on top of the built-in internal ranges |
| dashboard_configuration.security.trusted_proxies | list | `["0.0.0.0/0","::/0"]` | A list of network origins (IPv4 addresses, IPv4 CIDRs, IPv6 addresses or IPv6 CIDRs) from which to trust request's headers("X-Forwarded-For", "X-Real-IP") that contain alternative client IP. |
| dashboard_configuration.server.listen.disable | bool | `true` |  |
| dashboard_configuration.server.listen.host | string | `"0.0.0.0"` |  |
| dashboard_configuration.server.listen.port | int | `7080` |  |
| dashboard_configuration.server.max_request_body_size | int | `33554432` |  |
| dashboard_configuration.server.pprof.enable | bool | `true` |  |
| dashboard_configuration.server.pprof.host | string | `"127.0.0.1"` |  |
| dashboard_configuration.server.pprof.port | int | `6060` |  |
| dashboard_configuration.server.status.disable | bool | `false` |  |
| dashboard_configuration.server.status.host | string | `"127.0.0.1"` |  |
| dashboard_configuration.server.status.port | int | `7081` |  |
| dashboard_configuration.server.tls.cert_file | string | `""` |  |
| dashboard_configuration.server.tls.disable | bool | `false` |  |
| dashboard_configuration.server.tls.host | string | `"0.0.0.0"` |  |
| dashboard_configuration.server.tls.key_file | string | `""` |  |
| dashboard_configuration.server.tls.port | int | `7443` |  |
| dashboard_configuration.session_options_config.max_age | int | `86400` |  |
| dashboard_configuration.session_options_config.same_site | string | `"lax"` |  |
| dashboard_configuration.session_options_config.secure | bool | `true` |  |
| dashboard_configuration.telemetry.compression_level | int | `-1` |  |
| dashboard_configuration.telemetry.enable | bool | `true` |  |
| dashboard_configuration.telemetry.interval | int | `15` |  |
| dashboard_configuration.telemetry.max_metrics_size | int | `33554432` |  |
| dashboard_configuration.telemetry.metrics_batch_size | int | `4194304` |  |
| dashboard_service.annotations | object | `{}` |  |
| dashboard_service.ingress.annotations | object | `{}` |  |
| dashboard_service.ingress.className | string | `""` |  |
| dashboard_service.ingress.enabled | bool | `false` |  |
| dashboard_service.ingress.hosts[0].host | string | `"dashboard.local"` |  |
| dashboard_service.ingress.hosts[0].paths[0].path | string | `"/"` |  |
| dashboard_service.ingress.hosts[0].paths[0].pathType | string | `"ImplementationSpecific"` |  |
| dashboard_service.ingress.tls | list | `[]` |  |
| dashboard_service.port | int | `7080` |  |
| dashboard_service.tlsPort | int | `7443` |  |
| dashboard_service.trafficDistribution | string | `""` | Service traffic distribution preference (e.g. PreferSameZone). Empty omits the field. Supported values depend on the Kubernetes version and feature gates. |
| dashboard_service.type | string | `"ClusterIP"` |  |
| developer_portal.extraEnvVars | list | `[]` |  |
| developer_portal.extraInitContainers | list | `[]` |  |
| developer_portal.extraVolumeMounts | list | `[]` |  |
| developer_portal.extraVolumes | list | `[]` |  |
| developer_portal.image.pullPolicy | string | `"Always"` |  |
| developer_portal.image.repository | string | `"api7/api7-ee-developer-portal"` |  |
| developer_portal.image.tag | string | `"3.10.13"` |  |
| developer_portal.keyCertSecret | string | `""` |  |
| developer_portal.livenessProbe.failureThreshold | int | `10` |  |
| developer_portal.livenessProbe.initialDelaySeconds | int | `60` |  |
| developer_portal.livenessProbe.periodSeconds | int | `3` |  |
| developer_portal.livenessProbe.timeoutSeconds | int | `1` |  |
| developer_portal.podLabels | object | `{}` |  |
| developer_portal.readinessProbe.failureThreshold | int | `3` |  |
| developer_portal.readinessProbe.initialDelaySeconds | int | `10` |  |
| developer_portal.readinessProbe.periodSeconds | int | `3` |  |
| developer_portal.readinessProbe.timeoutSeconds | int | `1` |  |
| developer_portal.replicaCount | int | `1` |  |
| developer_portal.topologySpreadConstraints | list | `[]` | Topology Spread Constraints for pod assignment https://kubernetes.io/docs/concepts/workloads/pods/pod-topology-spread-constraints/ The value is evaluated as a template |
| developer_portal_configuration.database.dsn | string | `"postgres://api7ee:changeme@api7-postgresql:5432/api7ee"` |  |
| developer_portal_configuration.database.max_idle_time | string | `"30s"` |  |
| developer_portal_configuration.database.max_lifetime | string | `"1h"` | Maximum lifetime of a pooled connection. Bounded by default so that connections pinned to a primary demoted by a failover are eventually retired; do not set it to 0 |
| developer_portal_configuration.database.max_open_conns | int | `30` |  |
| developer_portal_configuration.database.timeout | string | `"5s"` |  |
| developer_portal_configuration.enable | bool | `true` |  |
| developer_portal_configuration.log.access_log | string | `"stdout"` |  |
| developer_portal_configuration.log.level | string | `"warn"` | Allowed values: `debug`, `info`, `warn`, `error` |
| developer_portal_configuration.log.output | string | `"stderr"` |  |
| developer_portal_configuration.security.ssrf_protection | object | `{"allow_list":[],"deny_list":[],"enable":false}` | ssrf_protection restricts the destinations the developer portal connects to when it requests a user-configured network endpoint (approval webhooks, the DCR client registration bridge). Disabled by default so internal endpoints keep working; enable to block SSRF to internal, loopback and link-local addresses. Cloud instance metadata addresses are always blocked. |
| developer_portal_configuration.security.ssrf_protection.allow_list | list | `[]` | CIDRs always permitted even if otherwise internal |
| developer_portal_configuration.security.ssrf_protection.deny_list | list | `[]` | extra CIDRs to block on top of the built-in internal ranges |
| developer_portal_configuration.server.listen.host | string | `"0.0.0.0"` |  |
| developer_portal_configuration.server.listen.port | int | `4321` |  |
| developer_portal_configuration.server.listen.tls.cert_file | string | `""` |  |
| developer_portal_configuration.server.listen.tls.enabled | bool | `true` |  |
| developer_portal_configuration.server.listen.tls.key_file | string | `""` |  |
| developer_portal_configuration.server.max_request_body_size | int | `33554432` |  |
| developer_portal_configuration.server.pprof.enable | bool | `true` |  |
| developer_portal_configuration.server.pprof.host | string | `"127.0.0.1"` |  |
| developer_portal_configuration.server.pprof.port | int | `6060` |  |
| developer_portal_configuration.server.status.disable | bool | `false` |  |
| developer_portal_configuration.server.status.host | string | `"127.0.0.1"` |  |
| developer_portal_configuration.server.status.port | int | `4322` |  |
| developer_portal_service.annotations | object | `{}` |  |
| developer_portal_service.ingress.annotations | object | `{}` |  |
| developer_portal_service.ingress.className | string | `""` |  |
| developer_portal_service.ingress.enabled | bool | `false` |  |
| developer_portal_service.ingress.hosts[0].host | string | `"developer-portal.local"` |  |
| developer_portal_service.ingress.hosts[0].paths[0].path | string | `"/"` |  |
| developer_portal_service.ingress.hosts[0].paths[0].pathType | string | `"ImplementationSpecific"` |  |
| developer_portal_service.ingress.tls | list | `[]` |  |
| developer_portal_service.port | int | `4321` |  |
| developer_portal_service.trafficDistribution | string | `""` | Service traffic distribution preference (e.g. PreferSameZone). Empty omits the field. Supported values depend on the Kubernetes version and feature gates. |
| developer_portal_service.type | string | `"ClusterIP"` |  |
| dp_manager.advertiseFromPodIP | bool | `false` | Advertise each replica's own pod IP for diagnostic agent sessions, injected from the downward API. Not needed in the ordinary case: the address is already derived from the connection the agent arrived on. Turn it on where that derivation is wrong -- notably a service mesh whose sidecar re-originates the inbound connection, which leaves the derived address a loopback one. |
| dp_manager.extraEnvVars | list | `[]` |  |
| dp_manager.extraInitContainers | list | `[]` |  |
| dp_manager.extraVolumeMounts | list | `[]` |  |
| dp_manager.extraVolumes | list | `[]` |  |
| dp_manager.image.pullPolicy | string | `"Always"` |  |
| dp_manager.image.repository | string | `"api7/api7-ee-dp-manager"` |  |
| dp_manager.image.tag | string | `"3.10.13"` |  |
| dp_manager.livenessProbe.failureThreshold | int | `10` |  |
| dp_manager.livenessProbe.initialDelaySeconds | int | `60` |  |
| dp_manager.livenessProbe.periodSeconds | int | `3` |  |
| dp_manager.livenessProbe.timeoutSeconds | int | `1` |  |
| dp_manager.podLabels | object | `{}` |  |
| dp_manager.readinessProbe.failureThreshold | int | `3` |  |
| dp_manager.readinessProbe.initialDelaySeconds | int | `10` |  |
| dp_manager.readinessProbe.periodSeconds | int | `3` |  |
| dp_manager.readinessProbe.timeoutSeconds | int | `1` |  |
| dp_manager.replicaCount | int | `1` |  |
| dp_manager.topologySpreadConstraints | list | `[]` | Topology Spread Constraints for pod assignment https://kubernetes.io/docs/concepts/workloads/pods/pod-topology-spread-constraints/ The value is evaluated as a template |
| dp_manager_configuration.consumer_cache.evict_interval | string | `"5s"` |  |
| dp_manager_configuration.consumer_cache.max_ttl | string | `"2h"` |  |
| dp_manager_configuration.consumer_cache.size | int | `50000` |  |
| dp_manager_configuration.database.dsn | string | `"postgres://api7ee:changeme@api7-postgresql:5432/api7ee"` |  |
| dp_manager_configuration.database.max_idle_time | string | `"30s"` |  |
| dp_manager_configuration.database.max_lifetime | string | `"1h"` | Maximum lifetime of a pooled connection. Bounded by default so that connections pinned to a primary demoted by a failover are eventually retired; do not set it to 0 |
| dp_manager_configuration.database.max_open_conns | int | `30` |  |
| dp_manager_configuration.database.timeout | string | `"5s"` |  |
| dp_manager_configuration.developer_cache.evict_interval | string | `"5s"` |  |
| dp_manager_configuration.developer_cache.max_ttl | string | `"2h"` |  |
| dp_manager_configuration.developer_cache.size | int | `50000` |  |
| dp_manager_configuration.jaeger.collector_addr | string | `"http://api7-jaeger:4318"` |  |
| dp_manager_configuration.jaeger.timeout | string | `"30s"` |  |
| dp_manager_configuration.log.access_log | string | `"stdout"` |  |
| dp_manager_configuration.log.level | string | `"warn"` | Allowed values: `debug`, `info`, `warn`, `error` |
| dp_manager_configuration.log.output | string | `"stderr"` |  |
| dp_manager_configuration.prometheus.addr | string | `"http://api7-prometheus-server:9090"` |  |
| dp_manager_configuration.prometheus.basic_auth.password | string | `""` |  |
| dp_manager_configuration.prometheus.basic_auth.username | string | `""` |  |
| dp_manager_configuration.prometheus.remote_write_path | string | `"/api/v1/write"` |  |
| dp_manager_configuration.prometheus.timeout | string | `"30s"` |  |
| dp_manager_configuration.prometheus.tls.ca_file | string | `""` |  |
| dp_manager_configuration.prometheus.tls.cert_file | string | `""` |  |
| dp_manager_configuration.prometheus.tls.enable_client_cert | bool | `false` |  |
| dp_manager_configuration.prometheus.tls.insecure_skip_verify | bool | `false` |  |
| dp_manager_configuration.prometheus.tls.key_file | string | `""` |  |
| dp_manager_configuration.prometheus.tls.server_name | string | `""` |  |
| dp_manager_configuration.rate_limit.count | int | `1000` |  |
| dp_manager_configuration.rate_limit.enable | bool | `false` |  |
| dp_manager_configuration.rate_limit.time_window | int | `1` |  |
| dp_manager_configuration.server.listen.host | string | `"0.0.0.0"` |  |
| dp_manager_configuration.server.listen.port | int | `7900` |  |
| dp_manager_configuration.server.pprof.enable | bool | `true` |  |
| dp_manager_configuration.server.pprof.host | string | `"127.0.0.1"` |  |
| dp_manager_configuration.server.pprof.port | int | `6060` |  |
| dp_manager_configuration.server.status.disable | bool | `false` |  |
| dp_manager_configuration.server.status.host | string | `"127.0.0.1"` |  |
| dp_manager_configuration.server.status.port | int | `7901` |  |
| dp_manager_configuration.server.tls.host | string | `"0.0.0.0"` |  |
| dp_manager_configuration.server.tls.port | int | `7943` |  |
| dp_manager_service.annotations | object | `{}` |  |
| dp_manager_service.autoAssignNodePort | bool | `false` | Whether to set nodePort to the same value as the HTTP/HTTPS port when dp_manager_service.type is NodePort, make sure the nodePort to be in the valid NodePort range of kubernetes service. |
| dp_manager_service.ingress.annotations | object | `{}` |  |
| dp_manager_service.ingress.className | string | `""` |  |
| dp_manager_service.ingress.enabled | bool | `false` |  |
| dp_manager_service.ingress.hosts[0].host | string | `"dp-manager.local"` |  |
| dp_manager_service.ingress.hosts[0].paths[0].path | string | `"/"` |  |
| dp_manager_service.ingress.hosts[0].paths[0].pathType | string | `"ImplementationSpecific"` |  |
| dp_manager_service.ingress.tls | list | `[]` |  |
| dp_manager_service.nodePort | int | `nil` | The nodePort for HTTP service, only used if dp_manager_service.type is NodePort. If not set, a random port will be assigned by Kubernetes. |
| dp_manager_service.port | int | `7900` |  |
| dp_manager_service.tlsNodePort | int | `nil` | The nodePort for HTTPS service, only used if dp_manager_service.type is NodePort. If not set, a random port will be assigned by Kubernetes. |
| dp_manager_service.tlsPort | int | `7943` |  |
| dp_manager_service.trafficDistribution | string | `""` | Service traffic distribution preference (e.g. PreferSameZone). Empty omits the field. Supported values depend on the Kubernetes version and feature gates. |
| dp_manager_service.type | string | `"ClusterIP"` |  |
| encryption | object | `{"existingSecret":"","existingSecretKey":"keyring"}` | Control-plane database at-rest encryption (AES-256-GCM), off by default. The keyring is a comma-separated list of 32-byte keys (`base64:<base64>` or a raw 32-byte string); the first encrypts new writes, every listed key can decrypt. Keep it in a Secret, e.g. `kubectl create secret generic api7-encryption-keyring --from-literal=keyring="base64:$(openssl rand -base64 32)"`. Enable it in its own rollout, never with an upgrade (older binaries read encrypted values as plain text): upgrade every component first, then set the keyring on every component and restart them all, then run `/usr/local/api7/api7-ee-dashboard encryption re-encrypt` in the dashboard pod. Once enabled, keep the keyring through later upgrades. To rotate, prepend the new key on every component and restart them all before re-encrypting. Run re-encrypt again until it reports nothing left before removing an old key. Pause writes through the dashboard and the Admin API while enabling or rotating the keyring and while re-encrypting: a pod that does not have the new key yet cannot read data written with it. |
| encryption.existingSecret | string | `""` | Name of an existing Kubernetes Secret holding the at-rest encryption keyring. When set, API7_ENCRYPTION_KEYRING is injected into dashboard, dp-manager and developer-portal pods. Leave empty to keep the built-in legacy key. |
| encryption.existingSecretKey | string | `"keyring"` | Key within `existingSecret` holding the keyring string. |
| file_server.enabled | bool | `false` |  |
| file_server.extraEnvVars | list | `[]` |  |
| file_server.extraVolumeMounts | list | `[]` |  |
| file_server.extraVolumes | list | `[]` |  |
| file_server.image.pullPolicy | string | `"Always"` |  |
| file_server.image.repository | string | `"api7/api7-ee-file-server"` |  |
| file_server.image.tag | string | `"3.10.13"` |  |
| file_server.livenessProbe.failureThreshold | int | `10` |  |
| file_server.livenessProbe.initialDelaySeconds | int | `60` |  |
| file_server.livenessProbe.periodSeconds | int | `3` |  |
| file_server.livenessProbe.timeoutSeconds | int | `1` |  |
| file_server.readinessProbe.failureThreshold | int | `3` |  |
| file_server.readinessProbe.initialDelaySeconds | int | `10` |  |
| file_server.readinessProbe.periodSeconds | int | `3` |  |
| file_server.readinessProbe.timeoutSeconds | int | `1` |  |
| file_server.replicaCount | int | `1` |  |
| file_server_configuration.database.dsn | string | `"postgres://api7ee:changeme@api7-postgresql:5432/api7ee"` |  |
| file_server_configuration.file_server.listen | string | `"0.0.0.0:8080"` |  |
| file_server_configuration.log.level | string | `"warn"` |  |
| file_server_configuration.log.output | string | `"stderr"` |  |
| file_server_service.port | int | `8080` |  |
| file_server_service.type | string | `"ClusterIP"` |  |
| fullnameOverride | string | `""` |  |
| global.storageClass | string | `""` |  |
| imagePullSecret | string | `""` |  |
| jaeger.builtin | bool | `true` |  |
| jaeger.fullnameOverride | string | `"api7-jaeger"` |  |
| jaeger.jaeger.image.registry | string | `""` |  |
| jaeger.jaeger.image.repository | string | `"jaegertracing/jaeger"` |  |
| jaeger.jaeger.image.tag | string | `""` |  |
| nameOverride | string | `""` |  |
| nodeSelector | object | `{}` |  |
| podAnnotations | object | `{}` |  |
| podSecurityContext | object | `{}` |  |
| postgresql.auth.database | string | `"api7ee"` |  |
| postgresql.auth.password | string | `"changeme"` |  |
| postgresql.auth.username | string | `"api7ee"` |  |
| postgresql.builtin | bool | `true` |  |
| postgresql.fullnameOverride | string | `"api7-postgresql"` |  |
| postgresql.image.registry | string | `"docker.io"` |  |
| postgresql.image.repository | string | `"api7/postgresql"` |  |
| postgresql.image.tag | string | `"15.4.0-debian-11-r45"` |  |
| postgresql.primary.persistence.size | string | `"256Gi"` |  |
| postgresql.primary.service.ports.postgresql | int | `5432` |  |
| postgresql.readReplicas.persistence.size | string | `"256Gi"` |  |
| postgresql.readReplicas.service.ports.postgresql | int | `5432` |  |
| prometheus.alertmanager.enabled | bool | `false` |  |
| prometheus.builtin | bool | `true` |  |
| prometheus.fullnameOverride | string | `"api7-prometheus"` |  |
| prometheus.server.configuration | string | `""` |  |
| prometheus.server.enableAdminAPI | bool | `true` |  |
| prometheus.server.enableRemoteWriteReceiver | bool | `true` |  |
| prometheus.server.existingSecret | string | `""` |  |
| prometheus.server.image.registry | string | `"docker.io"` |  |
| prometheus.server.image.repository | string | `"api7/prometheus"` |  |
| prometheus.server.image.tag | string | `"2.48.1-debian-11-r0"` |  |
| prometheus.server.persistence.enabled | bool | `true` |  |
| prometheus.server.persistence.size | string | `"120Gi"` |  |
| prometheus.server.rbac.create | bool | `false` |  |
| prometheus.server.retention | string | `"14d"` |  |
| prometheus.server.service.ports.http | int | `9090` |  |
| prometheus.server.service.type | string | `"ClusterIP"` |  |
| prometheus.server.serviceAccount.create | bool | `false` |  |
| prometheus.server.updateStrategy.type | string | `"Recreate"` |  |
| resources | object | `{}` |  |
| securityContext | object | `{}` |  |
| serviceAccount.annotations | object | `{}` |  |
| serviceAccount.create | bool | `true` |  |
| serviceAccount.name | string | `""` |  |
| tolerations | list | `[]` |  |
| topologySpreadConstraints | list | `[]` | Topology Spread Constraints for pod assignment https://kubernetes.io/docs/concepts/workloads/pods/pod-topology-spread-constraints/ The value is evaluated as a template |

