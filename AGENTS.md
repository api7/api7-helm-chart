# AGENTS.md — API7 EE Helm Charts

This repo (`api7/api7-helm-chart`) holds the Helm charts for API7 EE components and publishes them to the public Helm repo `https://charts.api7.ai` (served from the `gh-pages` branch via a custom domain).

| chart | directory | chart version == EE version? |
|---|---|---|
| `api7ee3` (Control Plane / Dashboard) | `charts/api7` | yes — appVersion is the EE version |
| `gateway` (Data Plane) | `charts/gateway` | yes — appVersion is the EE version |
| `api7-ingress-controller` | `charts/ingress-controller` | no — independent product version |
| `developer-portal-fe` | `charts/developer-portal-fe` | no — independent product version |
| `aisix-cp` (AISIX private-deployment control plane) | `charts/aisix-cp` | no — independent product version (source of truth: `api7/AISIX-Cloud` `helm/aisix-cp`) |
| `aisix` (AISIX AI gateway data plane) | `charts/aisix` | no — independent product version; **this repo is the source of truth** (unlike `aisix-cp`, no dev-repo counterpart to sync from) |
| `ngxdig` (eBPF flame-graph / diagnosis agent, DaemonSet) | `charts/ngxdig` | no — independent product version (source of truth: `api7/ngx-flame`) |

## Multi-line maintenance model

API7 EE supports several release lines at once (e.g. 3.9.x and 3.10.x). The charts must let each line receive patches without disturbing the others.

### Branch layout

- **`main`** = the latest (newest) release line, e.g. 3.10.x today.
- **`release/<major>.<minor>`** = a historical line, e.g. 3.9.x on `release/3.9`, 3.8.x on `release/3.8`. The EE major is always `3`; the minor is the "feature line".

### When to cut a line (invariant)

**`main` always equals the latest line.** When the latest moves from 3.10 to 3.11, first `git branch release/3.10 main` to freeze the old line, **then** bump `main` to 3.11. This guarantees every superseded line has a branch the moment it is superseded.

When creating `release/<x>.<y>`, branch from **the last published chart state of that line** (which carries that line's values/templates) — not from `main` renumbered, since `main` may already carry config that only exists in a newer line.

### Version numbering (load-bearing — governs `helm upgrade`)

For charts whose **appVersion is the EE version** (`api7ee3`, `gateway`):

- the chart's `major.minor` **mirrors the EE minor**: `main` (3.10) uses `3.10.*`, `release/3.9` uses `3.9.*`.
- the chart's `patch` is **this line's own counter**, decoupled from the app patch (the EE patch). Each line starts at `.0`. So a `chart 3.10.0` may deploy `appVersion 3.10.1` — `appVersion` is the source of truth for the image version; the chart patch only means "the Nth chart on this line".

Why: in the shared `charts.api7.ai` index, `3.9.x < 3.10.x`, so a plain `helm upgrade` always stays on the newest line and is never dragged back to an older line by a later patch release, while users who want to stay on an older line pin it with `--version '~3.9'`. An opaque linear scheme (e.g. `0.18.x`) would let a later 3.9 patch sort above 3.10 and break that ordering.

Cost: within a single line the chart can no longer use a major bump for breaking changes — but a maintenance line should only take backward-compatible bug fixes; breaking changes ride the next minor (a new EE line).

For **independently-versioned sub-charts** (`ingress-controller`, `developer-portal-fe`): their version axis is not the EE minor, so they are **shared across EE lines and not forked per line** by default. Only fork them onto their **own product minor** when an older EE line must ship a different version of them and keep patching it.

The **AISIX charts (`aisix-cp`, `aisix`) release as a pair**, on the AISIX OP version axis rather than the EE one: at each OP release both get `version` **and** `appVersion` set to that release. `appVersion` pins the image tag on both sides, so the two charts must never carry different `appVersion`s — a control plane and a data plane from different releases is not a combination we ship.

A fix that is **chart-only** — no new image — publishes by bumping that chart's `version` alone and leaving `appVersion` on the release it deploys, so the two charts may carry different `version`s while their `appVersion`s stay equal (which is the invariant that actually matters). `version` can therefore run **ahead** of `appVersion`, exactly as it may on the EE charts. Consequence for the next release: take a `version` **above the highest already published for that chart**, not simply equal to the app version — `CR_SKIP_EXISTING` skips an already-released number and the workflow still reports success, so a collision publishes nothing and says nothing. `charts/aisix` went to `0.10.1` on `appVersion 0.10.0` this way (#354).

## Release decision

When releasing the chart for EE `X.Y.Z`:

- `X.Y` is the latest line (== `main`'s current line) → edit **`main`**.
- otherwise → edit **`release/X.Y`** (cut it first per "When to cut a line" if it does not exist).

Operational rule: **on any `release/*` branch, only bump the charts you actually intend to re-release for that line; leave the rest at their existing versions** so `CR_SKIP_EXISTING` skips them — this avoids colliding numbers in a sub-chart's linear version space.

## Release mechanism

`.github/workflows/release.yaml` runs chart-releaser (submodule `helm/chart-releaser-action`) on push to `main` or `release/**`: it creates a GitHub Release + `.tgz` asset per new version and merges the update into the `gh-pages` `index.yaml`. Notes:

- triggers include `main` and `release/**`, so a push to an older line publishes its own charts.
- top-level `concurrency: { group: helm-chart-release, cancel-in-progress: false }`: all lines share one index, so releases must be serialized and an in-progress run must never be cancelled, or a release could be dropped.
- `CR_SKIP_EXISTING: true`: already-released versions are skipped and the index is merged (not overwritten), so multiple branches are safe.
- the GitHub Release tag is `<chart>-<version>` (e.g. `gateway-3.9.0`); the numbering rule keeps it unique across lines.
- **a green release run does not mean published.** chart-releaser pushes one `gh-pages` commit per chart it releases, and pushes landing seconds apart get throttled: the Pages build is rejected before it runs (`status: errored`, `duration: 0`) while the workflow still reports success and the GitHub Release still exists. `charts.api7.ai` then keeps serving the previous `index.yaml`, so `helm repo update` never sees the new chart — and nothing alerts. Releasing two lines together (a `main` PR and a `release/*` PR merged back to back) reliably triggers it. After any release check `gh api repos/api7/api7-helm-chart/pages/builds --jq '.[0]'`; on a `duration: 0` error re-run it with `gh api --method POST repos/api7/api7-helm-chart/pages/builds` — the same commit builds fine on retry. `gh-pages`'s `index.yaml` is the source of truth for what chart-releaser produced; the served copy tells you what users can actually install.
- `ci.yaml` (lint / ct install / helm-docs) also covers `release/**`.
- after editing a chart, regenerate **every** chart's `README.md` with `helm-docs --chart-search-root=charts` — the CI check diffs all of them, not just the one you touched. Build the binary the way CI does, `go install github.com/norwoodj/helm-docs/cmd/helm-docs@v1.13.1`, and keep it first on `PATH` (the `helm-docs` pre-commit hook runs whatever it finds there). A **released** helm-docs binary — any version, v1.13.1's own tarball included — has a version string baked in and therefore appends an `Autogenerated from chart metadata...` footer to every README that has no `README.md.gotmpl`, which CI then rejects; a `go install` build carries no version string and omits the footer.

## Chart layout and CI notes

- **`charts/gateway` is a standalone chart**, released on its own — not a dependency of `charts/api7` (whose only dependencies are prometheus, postgresql and jaeger) and not a submodule. A gateway values/template change touches only `charts/gateway/`, never `charts/api7` or its `Chart.lock`.
- **CI does not enforce a `version` bump.** `ci.yaml` runs `ct lint` / `ct install` with an explicit `--charts` list, which turns ct's version-increment check off. A README- or docs-only change needs no bump; bump `version` (patch) only when the change should be published by chart-releaser.
- Template unit tests use helm-unittest (the `unit-tests` job in `ci.yaml`, plugin pinned there): suites are `charts/<chart>/tests/*_test.yaml`, run with `helm unittest charts/<chart> --file "tests/**/*_test.yaml"`. A chart that gains a `tests/` directory needs `/tests/` (anchored, so `templates/tests/` hooks still ship) in its `.helmignore`, or the suites ship in the published package; add the chart to that job too.
- A chart with a `README.md.gotmpl` gets its README generated from it: put usage text in the gotmpl, then regenerate.
- `ct lint` reads every `charts/<chart>/ci/*-values.yaml` of the charts in the `Lint` step. `ct install` runs only for `api7`, `gateway`, `ingress-controller` and `ngxdig`, and deploys each of their `ci/*-values.yaml` for real into a fresh namespace on kind with nothing pre-created; `aisix` is installed only by its own `helm install` steps, and `aisix-cp` / `developer-portal-fe` are lint-only. A values file that references a user-provided Secret therefore cannot live in the `ci/` directory of a ct-installed chart — ct would still install it in its own namespace, even if a separate step pre-creates the Secret elsewhere. Put such a file outside `ci/` and install it from a dedicated step that creates the Secret first and runs plain `helm install` (the aisix listeners test works this way only because `aisix` is not ct-installed), or verify the rendering locally with `helm template`.

- `charts/gateway`'s generated Admin API keys are checked against a running gateway by `.github/scripts/gateway-admin-keys-e2e.sh` (upgrade from inline keys, key-keeping upgrade, refused upgrade after the Secret is deleted); run it locally with `KUBE_CONTEXT=<kind context>` after changing the credential templates.

## Gateway chart: which config to expose

The gateway chart's `values.yaml`/configmap mirror the gateway's `conf/config-default.yaml`, **except** for config the control plane owns and delivers to the DP at runtime via the heartbeat config payload / etcd. Never expose these in the chart (a chart-set value would be overridden or would fight the CP):

- `apisix.data_encryption` and `apisix.ssl.key_encrypt_salt` — per-gateway-group keyring (CP `GetDataplaneConfig`)
- `api7ee.consumer_proxy`, `api7ee.developer_proxy`, `api7ee.telemetry` — CP system settings
- dynamic service discovery (`api7_discovery`, K8s/Nacos) — configured per gateway group in the Dashboard
- the enabled `plugins` / `stream_plugins` list — CP manages it through the etcd `/plugins` key, including custom plugins

When adding values, keep defaults identical to `config-default.yaml` so a default render changes nothing. To verify a rendered config is valid, extract `config.yaml` from the rendered configmap and run it through the real image: `docker run --rm --entrypoint sh -v $PWD/config.yaml:/usr/local/apisix/conf/config.yaml api7/api-gateway:<ver> -c 'apisix init'` — the config schema is validated at init.

## aisix chart: application settings are explicit values rendered to a ConfigMap

Every application setting `charts/aisix` deploys is declared explicitly in `values.yaml` and reaches the gateway as its config file through a ConfigMap. `extraEnvVars` is for system-level environment (`TZ`) and for variables a standalone resources file references — never the documented way to set a gateway setting, even though an `AISIX_*` variable there still overrides the file.

How the chart implements it:

- `config:` mirrors the gateway's startup file one-to-one — the same section and key names as `config.example.yaml` / `crates/aisix-core/src/config.rs` in `api7/aisix` — with every key listed at the gateway's own default (`null` = omitted = gateway default). No chart-specific renaming. `aisix.configFile` in `_helpers.tpl` renders it into `templates/configmap.yaml` in both modes, fills the chart-owned keys for the mode, and drops nulls. The pod template carries `checksum/config` and `checksum/secret`, so a change rolls the pods.
- `config-policy.yaml` is the single list of what `config:` does not carry: `owned` keys the chart sets from its other values (listen addresses, `listeners`, `rateLimit`, `controlPlane`, `standalone`, `admin`, most of `etcd`), and `secrets` — credential-bearing keys, set only through `configSecrets` and wired as `secretKeyRef` env. The render fails when `config:` names either kind. Credentials never go into the ConfigMap: where the gateway has a `*_file` key (the control-plane mTLS bundle) the Secret is mounted as a file, otherwise it is a chart-managed `secretKeyRef` env var.
- `.github/scripts/check-aisix-config-drift.py` compares `config:` with `config.reference.json` from `api7/aisix` at `v<appVersion>` (falling back to `main` for a tag that predates the file), minus `config-policy.yaml`. So a new gateway key, a changed default, or a new chart-owned/secret key is a `values.yaml` or `config-policy.yaml` edit, made with the chart bump that moves `appVersion` to the release that has it — not earlier, since the chart only runs its own `appVersion` image and an older gateway rejects unknown keys.
- `config-policy.yaml` also lists, under `optional`, the documented sub-keys of the blocks that are off unless written (`cache.redis`, `ratelimit.redis`); the drift check fails on a gateway sub-key there that none of the three lists accounts for.
- A release that sets `AISIX_MANAGED__CP_*_PEM` through `extraEnvVars` keeps the pre-file wiring (PEM env vars from the bundle Secret, no `cp_*_file`, no mount): the gateway rejects a PEM and a file for the same slot. The helm-unittest suites in `charts/aisix/tests/` pin that and the refusals; extend them when the rendering changes.
- `.github/scripts/aisix-config-boot.sh` boots the `appVersion` image on the rendered file in both modes with `ci/config-values.yaml`; run it locally after changing `config:` or `aisix.configFile`.
- Values keys are a compatibility surface for `helm upgrade` from released charts, `--reuse-values` included — and `--reuse-values` replaces the new chart's defaults with the old release's values, so a template must treat a new values key as possibly absent (`| default dict`).

## developer-portal-fe chart: config is a pass-through

`config.yaml` is rendered from `developerPortal.config`, which carries the application's whole config schema (owned by `api7/api7ee-developer-portal`, `apps/site/src/lib/config/schema.ts`). **Do not hoist schema fields into their own `.Values` keys** — a dedicated key plus template plumbing per field mirrors that schema, drifts on every application release, and leaves two ways to set one field. Only the connection settings the chart itself owns are templated, and they are merged over the block, so a user cannot replace the `${PORTAL_TOKEN}` / `${DB_URL}` / `${AUTH_SECRET}` placeholders with literal credentials — those placeholders stay in the ConfigMap and resolve from Secret-backed env vars at startup.

That is not a licence to skip chart releases: pass-through only means a user is never *blocked* on one, while `values.yaml` is still how they find out an option exists. When the application adds config worth surfacing, add it under `developerPortal.config` and cut a chart release. Write it as a commented example rather than a live default — a live default pins the application's default of that day into the chart and keeps overriding it after the application moves on.

To verify a rendered config, start the image with it: `docker run --rm -v $PWD/config.yaml:/app/apps/site/config.yaml -e PORTAL_TOKEN=x -e DB_URL=x -e AUTH_SECRET=$(head -c 32 /dev/zero | tr '\0' a) api7/api7-ee-developer-portal-fe:<ver>` — reaching the `Portal URL:` line means the config validated (the portal/database checks after it need a live backend, so the container then exits). The image is distroless since 0.15: it has no shell and no separate preflight script. That mount path is fixed: the server looks for `config.yaml` in its working directory, `/app/apps/site`.

## User upgrade guidance

- Follow the latest line: `helm repo update && helm upgrade <release> api7/<chart>` (picks the highest version, always the newest EE line).
- Pin an older line: `helm upgrade <release> api7/<chart> --version '~3.9'` (stays on 3.9.x and takes that line's chart patches without jumping to 3.10).
