# api7-ingress-controller

![Version: 0.1.29](https://img.shields.io/badge/Version-0.1.29-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 2.2.1](https://img.shields.io/badge/AppVersion-2.2.1-informational?style=flat-square)

Ingress Controller for API7

## Maintainers

| Name | Email | Url |
| ---- | ------ | --- |
| API7 | <support@api7.ai> | <https://api7.ai> |

## Source Code

* <https://github.com/api7/api7-helm-chart>

## Upgrading

Helm never applies `crds/` after the first install, so apply the CRDs yourself before upgrading:

```sh
helm repo update
helm pull api7/api7-ingress-controller --untar
kubectl apply --server-side --force-conflicts -f api7-ingress-controller/crds/
helm upgrade [RELEASE_NAME] api7/api7-ingress-controller --namespace [NAMESPACE]
```

Skipping this does not fail. `helm upgrade` reports success and the controller silently stops
reconciling anything whose CRD it did not get.

### To 0.1.29

The adc sidecar moves from 0.30.2 to 0.33.1, the Rust implementation. Its probes are now
configurable through `adc.livenessProbe` and `adc.readinessProbe`. The readiness probe timeout
defaults to 10s instead of the Kubernetes default of 1s.

### To 0.1.26 (api7-ingress-controller 2.2.0)

Gateway API moves to v1.6.0, where `v1alpha2` is no longer served: change your own TCPRoute,
TLSRoute and UDPRoute manifests to `v1`. Objects already in the cluster are converted in place.

Needs Kubernetes 1.30+, since the bundled Gateway API CRDs include a `ValidatingAdmissionPolicy`;
the controller recommends 1.31+ and only warns below it.

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| adc.image.pullPolicy | string | `"IfNotPresent"` |  |
| adc.image.repository | string | `"ghcr.io/api7/adc"` |  |
| adc.image.tag | string | `"0.33.1"` |  |
| adc.livenessProbe | object | `{"initialDelaySeconds":10,"periodSeconds":10,"timeoutSeconds":10}` | Liveness probe timing of the adc sidecar (/healthz/ready on port 3001) |
| adc.logLevel | string | `"info"` |  |
| adc.readinessProbe | object | `{"initialDelaySeconds":5,"periodSeconds":5,"timeoutSeconds":10}` | Readiness probe timing of the adc sidecar (/healthz/ready on port 3001) |
| adc.resources | object | `{}` |  |
| adc.securityContext | object | `{}` |  |
| autoscaling.enabled | bool | `false` |  |
| autoscaling.minReplicas | int | `1` |  |
| config.controllerName | string | `"apisix.apache.org/apisix-ingress-controller"` |  |
| config.disableGatewayApi | bool | `false` |  |
| config.enableHTTP2 | bool | `false` |  |
| config.enableServer | bool | `false` |  |
| config.execADCTimeout | string | `"15s"` |  |
| config.leaderElection.disable | bool | `false` |  |
| config.leaderElection.id | string | `"apisix-ingress-controller-leader"` |  |
| config.leaderElection.leaseDuration | string | `"15s"` |  |
| config.leaderElection.renewDeadline | string | `"10s"` |  |
| config.leaderElection.retryPeriod | string | `"2s"` |  |
| config.listenerPortMatchMode | string | `"off"` | How a Gateway API route is matched to a listener port: `off`, `auto` or `explicit`. |
| config.logLevel | string | `"info"` |  |
| config.metricsAddr | string | `":8080"` |  |
| config.namespaceSelector | list | `[]` | Label selectors of the namespaces whose Ingress and apisix.apache.org/v2 resources are synced. A namespace is selected when its labels match all entries, and the values given for the same key are ORed, so `["team=a", "team=b", "env=prod"]` selects the namespaces labeled `team in (a,b)` that are also labeled `env=prod`. Empty selects all namespaces. |
| config.probeAddr | string | `":8081"` |  |
| config.provider.initSyncDelay | string | `"20m"` |  |
| config.provider.syncPeriod | string | `"1h"` |  |
| config.provider.type | string | `"api7ee"` |  |
| config.secureMetrics | bool | `false` |  |
| config.serverAddr | string | `"127.0.0.1:9092"` |  |
| deployment.affinity | object | `{}` |  |
| deployment.annotations | object | `{}` |  |
| deployment.image.pullPolicy | string | `"IfNotPresent"` |  |
| deployment.image.repository | string | `"api7/api7-ingress-controller"` |  |
| deployment.image.tag | string | `"2.2.1"` |  |
| deployment.nodeSelector | object | `{}` |  |
| deployment.podAnnotations | object | `{}` |  |
| deployment.podSecurityContext.fsGroup | int | `2000` |  |
| deployment.replicas | int | `1` |  |
| deployment.resources | object | `{}` | Set pod resource requests & limits |
| deployment.securityContext | object | `{}` |  |
| deployment.tolerations | list | `[]` |  |
| deployment.topologySpreadConstraints | list | `[]` |  |
| fullnameOverride | string | `""` |  |
| labelsOverride | object | `{}` |  |
| nameOverride | string | `""` |  |
| podDisruptionBudget | object | `{"enabled":false,"maxUnavailable":1,"minAvailable":"90%"}` | See https://kubernetes.io/docs/tasks/run-application/configure-pdb/ for more details |
| podDisruptionBudget.enabled | bool | `false` | Enable or disable podDisruptionBudget |
| podDisruptionBudget.maxUnavailable | int | `1` | Set the maxUnavailable of podDisruptionBudget |
| podDisruptionBudget.minAvailable | string | `"90%"` | Set the `minAvailable` of podDisruptionBudget. You can specify only one of `maxUnavailable` and `minAvailable` in a single PodDisruptionBudget. See [Specifying a Disruption Budget for your Application](https://kubernetes.io/docs/tasks/run-application/configure-pdb/#specifying-a-poddisruptionbudget) for more details |
| webhook.certificate.provided | bool | `false` | Set to true if you want to provide your own certificate |
| webhook.enabled | bool | `true` | Enable or disable admission webhook |
| webhook.failurePolicy | string | `"Ignore"` | Failure policy for the webhook (Fail or Ignore) |
| webhook.port | int | `9443` | The port for the webhook server to listen on |
| webhook.timeoutSeconds | int | `10` | Timeout in seconds for the webhook |
