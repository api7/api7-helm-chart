# developer-portal-fe

![Version: 0.3.0](https://img.shields.io/badge/Version-0.3.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: 0.15.3](https://img.shields.io/badge/AppVersion-0.15.3-informational?style=flat-square)

A Helm chart for API7 Developer Portal Frontend

## Maintainers

| Name | Email | Url |
| ---- | ------ | --- |
| API7 | <support@api7.ai> | <https://api7.ai> |

## Requirements

| Repository | Name | Version |
|------------|------|---------|
| https://charts.bitnami.com/bitnami | postgresql | 12.12.10 |

## Install

```sh
helm repo add api7 https://charts.api7.ai
helm repo update

helm install developer-portal-fe api7/developer-portal-fe --namespace api7 --create-namespace
```

## Configuring the portal application

The chart renders the application's `config.yaml` from `developerPortal.config`:
the block is copied into the file as it is written, and the connection settings
below are then merged over it. Any field the application's config schema accepts
can be set there — `app.name`, `app.desc`, `auth.emailAndPassword`,
`auth.genericOAuthProviders`, `db.ssl`, and so on — without waiting for a chart
release. Which fields exist depends on the deployed application version
(`developerPortal.image.tag`).

These are the paths the chart owns. They are merged in last, so they always win
over `developerPortal.config` and setting them there has no effect:

| Config path | Comes from |
| :--- | :--- |
| `portal.url` | `portal.url` |
| `portal.token` | `${PORTAL_TOKEN}` — Secret (`portal.existingSecret`) |
| `db.url` | `${DB_URL}` — Secret (`db.existingSecret`) |
| `auth.secret` | `${AUTH_SECRET}` — Secret (`auth.existingSecret`) |
| `app.baseURL`, `app.trustedOrigins` | `app.baseURL`, `app.trustedOrigins` |

Changing `developerPortal.config` rolls the Pods automatically — the Deployment
carries a checksum of the rendered ConfigMap.

### Keep credentials out of the ConfigMap

`developerPortal.config` is rendered into a ConfigMap, so it is the wrong place
for a client secret or a database password. The application substitutes
`${VAR}` and `${VAR:default}` in every string value of `config.yaml` at startup,
so put a placeholder in the config and inject the real value as an environment
variable with `developerPortal.extraEnvVars`:

```yaml
developerPortal:
  config:
    auth:
      genericOAuthProviders:
        - providerId: keycloak
          discoveryUrl: https://sso.example.com/realms/main/.well-known/openid-configuration
          clientId: devportal
          clientSecret: ${OIDC_CLIENT_SECRET}
  extraEnvVars:
    - name: OIDC_CLIENT_SECRET
      valueFrom:
        secretKeyRef:
          name: devportal-oidc
          key: client-secret
```

A missing variable is a startup error, not an empty string — the Pod fails
fast instead of running with a blank secret.

### Examples

Name and describe the portal:

```yaml
developerPortal:
  config:
    app:
      name: "Example APIs"
      desc: "Everything you need to build on Example."
```

Turn off password sign-in and require two-factor authentication:

```yaml
developerPortal:
  config:
    auth:
      emailAndPassword:
        enabled: false
      twoFactor:
        enabled: true
        required: true
```

Connect to a managed PostgreSQL that requires TLS, in its own schema:

```yaml
developerPortal:
  config:
    db:
      schema: portal
      ssl:
        rejectUnauthorized: true
        ca: ${DB_CA_PEM}
      pool:
        max: 30
        min: 2
```

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| affinity | object | `{}` |  |
| app.baseURL | string | `"http://localhost"` |  |
| app.trustedOrigins[0] | string | `"http://localhost"` |  |
| auth.existingSecret | string | `""` |  |
| auth.existingSecretKey | string | `"auth-secret"` |  |
| auth.secret | string | `""` |  |
| db.existingSecret | string | `""` |  |
| db.existingSecretKey | string | `"db-url"` |  |
| db.url | string | `"postgres://portal:portal123@developer-portal-fe-postgresql:5432/portal"` |  |
| developerPortal.config | object | `{"app":{"name":"Developer Portal"}}` | Developer Portal application config, copied into `config.yaml` with the chart-owned connection settings merged over it |
| developerPortal.extraEnvVars | list | `[]` |  |
| developerPortal.extraVolumeMounts | list | `[]` |  |
| developerPortal.extraVolumes | list | `[]` |  |
| developerPortal.image.pullPolicy | string | `"IfNotPresent"` |  |
| developerPortal.image.repository | string | `"api7/api7-ee-developer-portal-fe"` |  |
| developerPortal.image.tag | string | `"0.15.3"` |  |
| developerPortal.livenessProbe.failureThreshold | int | `10` |  |
| developerPortal.livenessProbe.initialDelaySeconds | int | `30` |  |
| developerPortal.livenessProbe.path | string | `"/"` |  |
| developerPortal.livenessProbe.periodSeconds | int | `10` |  |
| developerPortal.podAnnotations | object | `{}` |  |
| developerPortal.podLabels | object | `{}` |  |
| developerPortal.readinessProbe.failureThreshold | int | `3` |  |
| developerPortal.readinessProbe.initialDelaySeconds | int | `10` |  |
| developerPortal.readinessProbe.path | string | `"/"` |  |
| developerPortal.readinessProbe.periodSeconds | int | `5` |  |
| developerPortal.replicaCount | int | `1` |  |
| developerPortal.resources | object | `{}` |  |
| developerPortal.tlsRejectUnauthorized | bool | `true` |  |
| developerPortal.topologySpreadConstraints | list | `[]` |  |
| fullnameOverride | string | `""` |  |
| imagePullSecret | string | `""` |  |
| ingress.annotations | object | `{}` |  |
| ingress.className | string | `""` |  |
| ingress.enabled | bool | `false` |  |
| ingress.hosts[0].host | string | `"developer-portal.local"` |  |
| ingress.hosts[0].paths[0].path | string | `"/"` |  |
| ingress.hosts[0].paths[0].pathType | string | `"ImplementationSpecific"` |  |
| ingress.tls | list | `[]` |  |
| nameOverride | string | `""` |  |
| nodeSelector | object | `{}` |  |
| podAnnotations | object | `{}` |  |
| podSecurityContext | object | `{}` |  |
| portal.existingSecret | string | `""` |  |
| portal.existingSecretKey | string | `"portal-token"` |  |
| portal.token | string | `""` |  |
| portal.url | string | `"https://api7-developer-portal:4321"` |  |
| postgresql.auth.database | string | `"portal"` |  |
| postgresql.auth.password | string | `"portal123"` |  |
| postgresql.auth.username | string | `"portal"` |  |
| postgresql.builtin | bool | `true` |  |
| postgresql.fullnameOverride | string | `"developer-portal-fe-postgresql"` |  |
| postgresql.image.registry | string | `"docker.io"` |  |
| postgresql.image.repository | string | `"api7/postgresql"` |  |
| postgresql.image.tag | string | `"15.4.0-debian-11-r45"` |  |
| postgresql.primary.persistence.enabled | bool | `true` |  |
| postgresql.primary.persistence.size | string | `"10Gi"` |  |
| postgresql.primary.service.ports.postgresql | int | `5432` |  |
| resources | object | `{}` |  |
| securityContext | object | `{}` |  |
| service.annotations | object | `{}` |  |
| service.containerPort | int | `3001` |  |
| service.port | int | `80` |  |
| service.type | string | `"ClusterIP"` |  |
| serviceAccount.annotations | object | `{}` |  |
| serviceAccount.create | bool | `true` |  |
| serviceAccount.name | string | `""` |  |
| tolerations | list | `[]` |  |
| topologySpreadConstraints | list | `[]` |  |

## Upgrading

### To 0.3.0

The bundled application moves from 0.14.0 to 0.15.3. If you use
`auth.genericOAuthProviders`, single sign-on needs manual changes: without them,
sign-in fails or existing users lose access to their accounts. Follow these
steps in order.

1. Back up the portal database. The first new Pod migrates it, and 0.14.0 cannot
   create accounts in the migrated database, so going back to an earlier chart
   version means restoring this backup.

2. Check for duplicate accounts. The migration stops, and the new Pod does not
   start, if this query returns any row (add the schema name if you set
   `db.schema`):

   ```sql
   SELECT provider_id, account_id, count(*)
   FROM accounts
   GROUP BY provider_id, account_id
   HAVING count(*) > 1;
   ```

3. For each entry in `auth.genericOAuthProviders`, register the new callback URL
   at the identity provider. Keep the old one until the upgrade is finished.

   | Chart version | Callback URL |
   | :--- | :--- |
   | 0.2.x | `<app.baseURL>/api/auth/oauth2/callback/<providerId>` |
   | 0.3.0 | `<app.baseURL>/api/auth/callback/<providerId>` |

   The old path returns 404 after the upgrade. If an entry sets `redirectURI`,
   change it to the new URL in the values you upgrade with.

4. For each of these entries, set `accountIssuer` to `local:oauth:` followed by
   the `providerId`, exactly as it is written in `providerId`:

   ```yaml
   developerPortal:
     config:
       auth:
         genericOAuthProviders:
           - providerId: keycloak
             accountIssuer: "local:oauth:keycloak"
             discoveryUrl: https://sso.example.com/realms/main/.well-known/openid-configuration
             clientId: devportal
             clientSecret: ${OIDC_CLIENT_SECRET}
   ```

   The application now matches an account by issuer as well as by account ID, and
   the migration gives existing accounts this issuer. Without the setting, the
   issuer from the discovery document is used and existing accounts do not match:
   the user is rejected with `account_not_linked` if the identity provider
   returns `email_verified: false`, and gets a second account record if it
   returns `true`. Keep the setting after the upgrade.

   Without `accountIssuer`, the portal also needs the discovery URL to be
   reachable when it starts. If it is not, every request returns 500 and the
   probes restart the Pod. With it, the portal starts, but sign-in through that
   provider fails until the Pod is restarted with the discovery URL reachable.

5. Adjust overrides for the new image. It is distroless: it has no shell, and it
   runs as UID 65532 instead of 1001. This affects overrides that start a shell
   in the container, and file ownership on volumes added through
   `developerPortal.extraVolumes`.

6. Upgrade with the updated values. Until the rollout finishes, sign-ups that
   reach a remaining 0.14.0 Pod fail.

   ```sh
   helm repo update
   helm upgrade developer-portal-fe api7/developer-portal-fe --namespace api7 \
     --version 0.3.0 -f values.yaml
   ```

7. Sign in through each provider with an existing account, then remove the old
   callback URL from the identity provider.

`auth.socialProviders`, which could not be set on 0.14.0, can be used again. Its
callback URL is `<app.baseURL>/api/auth/callback/<provider>`; steps 3 and 4 do
not apply to it.

### To 0.2.0

The bundled application moves from 0.5.7 to 0.14.0, which requires `auth.secret`
to be at least 32 characters — a shorter secret fails validation at startup.
Rotate it before upgrading (`openssl rand -base64 32`); rotating signs existing
users out, so they will have to sign in again.

`auth.socialProviders` is the one config field to avoid on this application
version: its schema is mis-declared upstream and the Pod fails to start when the
field is set. Use `auth.genericOAuthProviders` instead.
