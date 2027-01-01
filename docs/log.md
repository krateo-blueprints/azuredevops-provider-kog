---
type: Log
title: azuredevops-provider-kog — log
description: Curated chronological history of azuredevops-provider-kog — notable changes and decisions, not a generated changelog.
resource: oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog
tags: [log, history]
timestamp: 2026-11-07T00:00:00Z
---

# Log

Curated history; release notes live in GitHub Releases.

## 2027-01-01 — oasgen-provider 1.26.2 (chart 0.39.1)

- Pinned oasgen-provider 1.26.2, from 1.26.1. It also hides a secret value in the controllers' logs where the value
  appears JSON-escaped or URL-escaped. No RestDefinition changes; the floors stay `>= 1.21.0`. A name of exactly 62
  characters still does not deploy.
- New section: [using a Configuration from another namespace](./usage.md#using-a-configuration-from-another-namespace),
  with the optional check of oasgen-provider 1.26.0. It is off by default. Measured off, on without a grant, on with one,
  and off again, with all 25 kinds.
- Measured with a stand-in for Azure DevOps: fresh installations, updates from 1.21.0, 1.24.2, 1.25.0 and 1.26.1, and going
  back: [results](./usage.md#upgrading-oasgen-provider-to-1262).
- Measured against a real Azure DevOps organization before the release (kind, Kubernetes 1.36, core-provider 2.13.206,
  Microsoft Entra token): all 25 kinds created, and changed and deleted where the kind supports it. A `Pipeline` queue
  removed outside the resource was put back after 117 seconds. Nothing was left behind.

## 2027-01-01 — Showing why a second installation is refused

- From core-provider 2.13.196 the refusal of a second installation names only the file and the line. The platform can show
  the chart's explanation by listing the chart in `errorTexts.additionalCheckedCharts`
  ([usage](./usage.md#one-installation-per-kind-and-cluster)). The chart is unchanged.
- Measured with the published chart 0.39.0 against a real Azure DevOps organization (kind, Kubernetes 1.36, core-provider
  2.13.206): a fresh installation, and an update from 0.38.0 on oasgen-provider 1.24.2 with six live objects.

## 2027-01-01 — oasgen-provider 1.26.1 (chart 0.39.0)

- Pinned oasgen-provider 1.26.1, from 1.24.2. No RestDefinition changes; the floors stay `>= 1.21.0`. Go straight to
  1.26.1, not to 1.26.0.
- Names over 52 characters stay fine (1.26.0 and later have the repair). A name of exactly 62 characters still does not
  deploy ([which names](../chart/README.md#a-name-of-exactly-62-characters)).
- Measured with chart 0.39.0 on 1.26.1 (kind, a stand-in for Azure DevOps): 25 of 25 Ready as `ado` and as
  `azuredevops-provider-kog` through Krateo, and as `azuredevops-provider-kog` with helm; 23 of 25 with a 30-character helm
  release, which gives two names of 62 characters. Updates from 1.21.0, 1.24.2 and 1.25.0, and going back to 1.24.2 and
  1.21.0: [results](./usage.md#upgrading-oasgen-provider-to-1262).
- Measured against a real Azure DevOps organization before the release (kind, Kubernetes 1.36, core-provider 2.13.206,
  Microsoft Entra token): all 25 kinds created, and changed and deleted where the kind supports it. A `Pipeline` queue
  removed outside the resource was put back after 114 seconds. Nothing was left behind.
- See [usage](./usage.md#upgrading-oasgen-provider-to-1262).

## 2027-01-01 — Pipeline: the default queue (chart 0.38.0)

- `Pipeline` has a new optional field `spec.queue.name`, the project's agent queue the pipeline uses by default
  ([usage](./usage.md#the-default-queue-of-a-pipeline)). The oasgen-provider pin stays 1.24.2.
- Measured 2027-01-01 against Azure DevOps Services, with direct calls and with chart 0.37.0:
  - A pipeline created through `build/definitions` without `queue` has no default queue. Starting it is refused with
    HTTP 400 `No pool was specified.`, also when its YAML names a pool or uses `pool: server`. So a `Pipeline` made by
    the chart could not run, and a `Run` of it never became `Ready`.
  - With `queue: {name: "Azure Pipelines"}` in the create body it runs. Adding the queue with a later PUT repairs an
    existing pipeline.
  - A PUT without `queue` removes the queue a pipeline had.
  - A queue name that does not exist is refused with HTTP 400 `Agent pool <name> was not found.`
  - The GET returns `queue.name`.
- Fixed: a change made to a pipeline outside its resource was never seen, and the next change of the resource was refused
  ([usage](./usage.md#fixed-in-0380-a-pipeline-changed-outside-its-resource)). The read had an optional `revision`
  parameter, and the controller filled it from `status.revision`. The parameter is removed from the document. `Pipeline`
  was the only kind whose read had a parameter named like a field of its status.
  - Measured 2027-01-01 with direct calls: after an update, a GET with the old revision still returns the old definition,
    a GET without it returns the new one, and a PUT with the old revision is refused with HTTP 500.
- Live test on Azure DevOps Services, 2027-01-01, with the chart of this release built from its source, oasgen-provider
  1.24.2 and a Microsoft Entra token: all 25 kinds created, and changed and deleted where the kind supports it. In
  addition:
  - A `Run` of a pipeline with `spec.queue` ended `succeeded`.
  - A pipeline made without a queue: the run is refused with 400; `spec.queue` is added to the resource; the id stays the
    same and the run is accepted and succeeds.
  - The queue removed outside the resource was put back after 111 s (one measurement; the controller checks every 3 minutes).
  - After another change outside the resource, a rename through the resource was applied.

## 2026-12-31 — sign in with a Microsoft Entra token (chart 0.37.0)

- The config chart has a new value `authentication`: `basic` (default, a PAT) or `bearer`, a Microsoft Entra access token
  of a service principal or managed identity. The token lives about one hour; renewing it in the Secret is up to you.
- All 25 OpenAPI documents declare the new scheme, so every Configuration CRD gains `spec.authentication.bearer`. With the
  default the config chart's objects are the same as with 0.36.1. The oasgen-provider pin stays 1.24.2.
- Upgrade the provider chart before you switch ([usage](./usage.md#signing-in-without-a-pat)).
- Measured 2026-12-31 against a real Azure DevOps organization with the charts before their release (kind, Kubernetes 1.36,
  oasgen-provider 1.24.2, `TeamProject` and `GitRepository`): 0.36.1 to 0.37.0 kept the ids and the PAT-style sign-in; all
  25 Configuration CRDs had the new method 182 s after the provider upgrade; after the switch to `bearer` and with the PAT
  Secret deleted, new repositories were created; the switch back to `basic` worked too.
- Same test: with an invalid token no repository was created, and it was created after a valid token was put back, without a
  restart. External Secrets 3.0.0 fetched and renewed the token, and the controllers used it.
- Measured 2026-12-31 with the published charts against a real Azure DevOps organization (kind, Kubernetes 1.36,
  core-provider 2.13.194, oasgen-provider 1.24.2), with Entra tokens and the default `basic`:
  - Fresh install of 0.37.0: 17 operations confirmed on TeamProject, GitRepository, GitPush, Pipeline, Environment and
    PipelinePermission (one named pipeline); a second installation refused; after removal, only what the README names
    differed in the cluster.
  - 0.36.1 to 0.37.0 with 6 live objects: same uids and Azure DevOps ids, none added or missing at Azure DevOps after the
    update; changing and deleting the same objects afterwards worked.
  - Not covered: the other 19 kinds, `bearer` with kinds other than `TeamProject` and `GitRepository`, removal in a wrong
    order, an update under load.
- Corrected: global PATs stop working on 2027-01-27, not 2026-12-01.

## 2026-12-29 — text fields are checked and quoted (chart 0.36.1)

- Every text value of both charts is written quoted, and `values.schema.json` checks it: names and the API group as
  Kubernetes names, Secret keys as Secret keys. A Secret key or name that looks like a number now stays text.
- With valid values the installed objects are the same as with 0.36.0.

## 2026-12-29 — oasgen-provider 1.24.2 (chart 0.36.0)

- Pinned oasgen-provider 1.24.2, from 1.24.0. No RestDefinition changes; the floors stay `>= 1.21.0`. 1.24.1 must not be
  installed: its charts run 1.25.0's images.
- 1.24.2 repairs RestDefinition names over 52 characters (measured with this chart). The
  documented name stays `ado`, because the floors allow versions without the repair.
- A name of exactly 62 characters still does not deploy ([which names](../chart/README.md#a-name-of-exactly-62-characters)).
- Measured with chart 0.36.0 on 1.24.2: 25 of 25 Ready as `ado` through Krateo and as `azuredevops-provider-kog` with helm and
  through Krateo; upgrades from 1.21.0, 1.24.0 and 1.25.0; the way back to 1.24.0 and 1.21.0. Installations stuck at 17 of
  25 on 1.24.0 and 1.25.0 recovered with the oasgen-provider upgrade alone. With a 30-character release name 23 of 25:
  two names of 62 characters.
- Measured 2026-12-29 with the published charts against a real Azure DevOps organization (kind, Kubernetes 1.36,
  core-provider 2.13.194):
  - Fresh install of 0.36.0: 17 operations confirmed on TeamProject, GitRepository, GitPush, Pipeline, Environment and
    PipelinePermission; a second installation refused; after removal, only what the README names differed in the cluster.
  - 0.35.0 on 1.24.0, then 1.24.2, then 0.36.0, with 6 live objects: same uids and Azure DevOps ids, none added or
    missing at Azure DevOps after the updates; changing and deleting the same objects afterwards worked.
  - Not covered: the other 19 kinds, removal in a wrong order, an update under load.
- See [usage](./usage.md#upgrading-oasgen-provider-to-1242).

## 2026-12-28 — docs: install with a short release name

- With oasgen-provider 1.22.0 to 1.25.0 a RestDefinition name over 52 characters never becomes Ready (measured with
  1.24.0; 1.22.0 to 1.25.0 have the same code). The documented
  helm command used the release name `azuredevops-provider-kog`, which is too long for two of the 25 kinds. It now uses
  `ado`. With all 25 kinds: at most 20 characters with helm, 11 for a composition name through Krateo
  ([the limit](../chart/README.md#keep-the-name-short)).
- Measured with chart 0.35.0 on oasgen-provider 1.24.0: 25 of 25 Ready at both limits, 23 of 25 one character above
  them. Through Krateo with the name `azuredevops-provider-kog`, 17 of 25.
- Also measured, chart 0.33.1 installed with helm as `azuredevops-provider-kog`: oasgen-provider 1.21.0 to 1.24.0 left the
  same two kinds not Ready, and going back to 1.21.0 made all 25 Ready again.
- Do not rename an existing installation. The upgrade steps to 1.22.0 and 1.24.0 now check the names first.
- No template changes.

## 2026-12-26 — oasgen-provider 1.24.0 (chart 0.35.0)

- Pinned oasgen-provider 1.24.0, from 1.22.0. No RestDefinition changes; the floors stay `>= 1.21.0`. Go straight to
  1.24.0: 1.23.0 is not needed in between, and should not be installed.
- A second copy of this chart that hangs in deletion is released by the update, and the first installation's
  controllers no longer read a copy's definition (1.22.0 did, when the copy's namespace sorted first).
- Measured 2026-12-26 with the published charts against a real Azure DevOps organization (kind, Kubernetes 1.36,
  core-provider 2.13.193):
  - Fresh install of 0.35.0: 17 operations confirmed on TeamProject, GitRepository, GitPush, Pipeline, Environment and
    PipelinePermission; a second installation refused; after removal, only what the README names differed in the cluster.
  - 0.34.1 on 1.22.0, then 1.24.0, then 0.35.0, with 6 live objects: same uids and Azure DevOps ids, none added or
    missing at Azure DevOps after the updates; changing and deleting the same objects afterwards worked.
  - Not covered: the other 19 kinds, removal in a wrong order, an update under load.
- See [usage](./usage.md#upgrading-oasgen-provider-to-1240).

## 2026-12-25 — the key Secrets that stay after removal (chart 0.34.1)

- With oasgen-provider 1.22.0, removing this chart leaves one Secret per kind,
  `<release>-<kind>-controller-digest-key`: a random key, not a credential (measured: 25 after removing all 25 kinds).
  0.34.0 did not name them. The package README now does, with a command that deletes this installation's only.
- No template changes.

## 2026-12-25 — oasgen-provider 1.22.0 (chart 0.34.0)

- Pinned oasgen-provider 1.22.0, from 1.21.0. No RestDefinition changes; the floors stay `>= 1.21.0`.
- No repeated password writes: a write to a referenced Secret that leaves the value unchanged no longer sends the
  password or token to Azure DevOps again (the four `ServiceEndpoint*` kinds).
- `GO-2026-7051` fixed.
- A second installation that shares a kind with a live one is now refused before anything is created
  ([usage](./usage.md#one-installation-per-kind-and-cluster)).
- **Change for helm accounts without `get` on CustomResourceDefinitions** (a namespace-only account): set
  `checkExistingInstallation: false` on install **and** upgrade, or both now fail.
- On the update: every generated controller restarts and gets a key Secret; the provider may now `create` Secrets; each
  resource with a Secret reference reports `AdoptedWithoutComparison` once. Do not change referenced Secrets meanwhile.
  Going back to 1.21.0 needs preparation. See [usage](./usage.md#upgrading-oasgen-provider-to-1220).

## 2026-12-25 — installable through Krateo, and a README in each package (chart 0.33.1)

- **Up to 0.33.0, neither chart could be installed through Krateo.** Krateo adds a top-level `global` value to every
  composition, and both `values.schema.json` set `additionalProperties: false` without declaring it, so helm refused the
  values (`additional properties 'global' not allowed`). Plain `helm install` was not affected. Both schemas now declare
  `global` as an object; every other unknown value is still refused.
- Both packages now carry a `README.md`: prerequisites, install through Krateo or helm, values, removal, and what stays
  after removal.
- No template changes. CI renders both charts with `global` and with an unknown value, and checks each package for its
  README. A release refuses a README that does not name the version being released.
- Measured before the release, both packages built from this change, on Kubernetes 1.36.4 with core-provider
  2.13.193 and oasgen-provider 1.21.0, installed through Krateo as the README says: 25 RestDefinitions Ready
  after about 3 minutes; TeamProject, GitRepository, GitPush, Pipeline, PipelinePermission and Environment
  created and read back in a real organisation; TeamProject, GitRepository, PipelinePermission and Environment
  also updated; those with a delete verb deleted, with a 404 afterwards; both packages removed in the README's order. Of the whole cluster, only what
  "What stays after removal" names was left.
- Control: Krateo refuses 0.33.0 with `ValuesSchemaViolation`, because its schema does not allow the `global`
  key Krateo adds.
- The README also says how to free a resource left in deletion because this chart was removed first
  ([oasgen-provider#1378](https://github.com/krateo-platformops/oasgen-provider/issues/1378)). Measured with a real
  repository: deleted in Azure DevOps 100 seconds after its ConfigMap was back. In that run the provider composition had
  also been created again first, which did not help. The steps as written, without that, were measured with a resource
  that never existed in Azure DevOps: gone after about 2 minutes.

## 2026-12-24 — oasgen-provider 1.21.0 (chart 0.33.0)

- Pinned oasgen-provider 1.21.0 ([release](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.21.0)), from 1.20.0, to be released as chart 0.33.0. The `krateo.io/requires-*` floors of both charts go from `>= 1.16.0` to `>= 1.21.0`.
- `TeamProject`: the update declares `omitUnchanged: [name]`, so an unchanged `name` is left out of the PATCH and a rename is
  still sent (oasgen-provider#1314). The known issue on the same-name rename notice is replaced by
  "TeamProject name on update" in usage, with the cases where `name` is still sent. No other RestDefinition changes.
- 1.21.0 fixes a fault that matters to `TeamProject`, the one kind here with `async`: a pending update overwrote the
  identity in status, and a rename that then failed created a second project (oasgen-provider#506, #1345). Measured on a
  stub vendor with the published 1.18.0 and 1.20.0; for other releases read from the source (0.54.0, 1.0.0, 1.16.0).
- Order: `oasgen-provider-crds`, then `oasgen-provider`, then chart 0.33.0. Going back needs chart 0.32.0 first: an older CRD
  drops `omitUnchanged` without an error, and the chart must be applied again after it.
- Limit, not affecting this chart: `omitUnchanged` has no effect on a field renamed by `requestFieldMapping` or
  `requestTransform` (oasgen-provider#1347, open). Still open: helm prints a refused allowlist entry (oasgen-provider#1336).
- Source-read, compare 1.20.0...1.21.0 (9 commits, 33 files): the two changes above; audit records name actor, verb, resource and
  cause, and an endpoint-policy refusal is recorded as denied; a `traceparent` header on calls to snowplow; a
  `POD_SERVICE_ACCOUNT` variable on generated controllers; an upstream CI check.
- Runbook checked against the 1.20.0...1.21.0 diff (source-read): no reason or message it quotes is changed.
- Added "Upgrading oasgen-provider to 1.21.0" to usage.
- Measured, 2026-12-23, chart 0.32.0 upgraded from oasgen-provider 1.20.0 to 1.21.0 against a real Azure DevOps organization
  (kind, Kubernetes 1.36): 195 checks in 12 suites, 0 failed. 25 of 25 RestDefinitions `Ready` with the 1.21.0 build, a
  `GitRepository` created on 1.20.0 kept its id, and 0 status writes were refused. A Secret-name change restarted no
  controller; an `rdc.env` add and remove rolled 25 of 25 controllers both times.
- Measured in the same run, `omitUnchanged: [name]` set by patching the live `TeamProject` RestDefinition (chart 0.33.0
  itself was not installed): without it a description edit carries `name`, with it it does not; a rename carries it in
  both. `status.id` in 449 samples over four async updates: 0 missing, 0 different. Not measured: that the email is no
  longer sent.
- Not run this time: the documented delete order of checks and `Environment`, and the `Run` on a hosted agent.

## 2026-12-22 — oasgen-provider 1.20.0 (chart 0.32.0)

- Pinned oasgen-provider 1.20.0 ([release](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.20.0)), from 1.19.0, to be released as chart 0.32.0. The `krateo.io/requires-*` floors stay `>= 1.16.0`. Chart 0.32.0 changes no RestDefinition.
- **Check before upgrading:** an `rdc.endpointAllowlist` entry that contains `@` (`https://user:password@host`). On 1.19.0 the controller
  refuses it at runtime and sends no writes. On 1.20.0 the `oasgen-provider` chart's values schema refuses it at install and upgrade, so helm
  names the entry and nothing reaches the cluster. Measured: `helm template` of the published 1.20.0 chart with such an entry fails with
  `does not match pattern '^[^@]*$'`; with bare hosts it renders. The error quotes the entry, so the credential shows in helm's output.
  The 1.20.0 release notes list it as breaking. This chart sets no allowlist.
- Source-read, compare 1.19.0...1.20.0 (5 commits, 24 files): (1) the values schema above (#1332); (2) generated controllers' pods
  get the six `app.kubernetes.io/*` labels and `ogen.krateo.io/api-group`, so every generated controller rolls once on the upgrade (#1324,
  #1326); the Deployment's `spec.selector` is not in the diff, so it is unchanged; (3) `conflictNotCreatedBody`, a new opt-in jq predicate on
  a create verb for a `409` body (#1317, #1330), which this chart does not set; (4) a documentation fix: audit rows carry trace
  context only when `OTEL_TRACING_ENABLED` is set (#1331).
- Source-read: the compare changes the RestDefinition CRD (an optional `conflictNotCreatedBody` on a verb), in both the generator's
  CRD and the `oasgen-provider-crds` chart. The order is CRDs chart, then provider, then chart 0.32.0, and it matters: a provider run
  against the old CRD has the field pruned from any RestDefinition that sets it. Nothing in this chart sets it.
- This chart's docs, runbook and examples select no pod or controller by label (they use `deploy/ado-<kind>-controller`): checked by grep.
- Not fixed in 1.20.0: the `TeamProject` same-name rename notice (oasgen-provider#1314). The known issue stays.
- Runbook checked against the 1.19.0...1.20.0 diff (source-read): no reason or message it quotes is in the diff.
- Added "Upgrading oasgen-provider to 1.20.0" to usage.
- Measured, chart 0.31.0 upgraded from oasgen-provider 1.19.0 to 1.20.0 against a real Azure DevOps organization (kind, Kubernetes 1.36): 195
  checks in 12 suites, 0 failed. All 25 controllers run the 1.20.0 build with 0 container restarts, a `GitRepository` created on 1.19.0 kept its
  Azure DevOps id, and 0 status writes were refused. An `rdc.env` change rolled 25 of 25 controllers, twice. A `Run` on a hosted agent and an
  agentless one each completed with one run. The documented delete order of checks and `Environment` left nothing behind; the wrong
  order still leaves the check CRs stuck, as on 1.16.0.
- Not tested by that run: a controller losing the race on its first status write (it did not occur in 5 attempts).

## 2026-12-22 — `preflight-refs` uses the shared check

- `.github/workflows/preflight-refs.yaml` now calls the shared workflow of krateo-platformops/.github (3.13.0, pinned by commit) and
  `hack/preflight-refs.py` is removed. The workflow keeps its name and triggers; the check row is now `preflight / preflight`. Both
  checks were run on this repository before the change and resolve the same reference, `OASGEN_IMAGE` in `lint.yaml`.

## 2026-12-22 — oasgen-provider 1.19.0 (chart 0.31.0)

- Pinned oasgen-provider 1.19.0 ([release](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.19.0)), from 1.18.0, to be released as chart 0.31.0. The `krateo.io/requires-*` floors stay `>= 1.16.0`.
- **Check before upgrading:** an `rdc.endpointAllowlist` entry that contains `@` (`https://user:password@host`) was accepted
  silently on 1.18.0. On 1.19.0 the controller refuses it and sends no writes at all until the entry is corrected. Remove the
  credential and leave the bare host. Measured, 1.18.0 and 1.19.0 side by side on one cluster; the 1.19.0 release notes list it as breaking.
- Source-read, compare 1.18.0...1.19.0 (4 commits, 7 files): one change in oasgen-provider's own runtime code, in the host
  policy of the rest-dynamic-controller (#1323, fixed in #1325). A credential in a server address's userinfo reached the audit record, the
  controller log and the Kubernetes events; upstream lists 0.50.0 through 1.18.0 as affected. Now userinfo in an allowlist
  entry is rejected, a non-numeric port is rejected, and the userinfo of what the policy returns is replaced by `REDACTED`.
  The controller is also built with a newer audit library (v0.13.0 to v0.22.0; its commit list names records and reasons for
  other components, its code was not read). The rest is a CI pin and upstream documentation.
- Source-read: the compare touches no file of the `oasgen-provider` or `oasgen-provider-crds` charts. No chart change and no
  special order: CRDs chart, then provider, then chart 0.31.0.
- Measured, one cluster, 2026-12-22, published 1.18.0 and 1.19.0 charts and images side by side: a credential in `spec.serverURL`,
  in the OpenAPI document's `servers[0]` or in the allowlist showed up in the audit record, the controller log and the events and
  status of the custom resource on 1.18.0, and nowhere on 1.19.0 (`https://REDACTED@host`). The credential was never sent to
  the host on either version (plain http measured, https not).
- This chart is not affected: its RestDefinitions carry no credential in any address. Checked by grep: no `serverURL`, no
  allowlist, the `servers:` of each of the 25 OpenAPI documents is a bare host, no `@` in any URL under `chart/` or `config-chart/`.
- Not fixed in 1.19.0: the `TeamProject` same-name rename notice (oasgen-provider#1314). The known issue stays.
- Runbook checked against the 1.18.0...1.19.0 diff (source-read): no reason or message it quotes is in the diff.
- Added "Upgrading oasgen-provider to 1.19.0" to usage.
- Regression of chart 0.30.0 with an upgrade from 1.18.0 to 1.19.0, live against Azure DevOps: all 25 controllers run the 1.19.0
  build. 191 of 194 checks passed at first. The 3 failures were races in the tests, not in the product: the controller corrected
  a permission drift within about a second, before the test had looked; and Azure DevOps gave no id yet for a project created a
  moment earlier, twice counted. Both tests were corrected and repeated on the same cluster and version: 34 of 34 passed.

## 2026-12-22 — docs: the 1.18.0 audit-message fix, measured (no release)

- A probe on 1.17.0 and then 1.18.0 confirmed the one behaviour change of 1.18.0: after a write that fails at the network
  level, the audit record no longer contains the request path and query. The usage guide said this was source-read only.
- Corrected the usage guide: it said that the URL's userinfo was also in those records. That was not measured, and is removed.

## 2026-12-22 — oasgen-provider 1.18.0 (chart 0.30.0)

- Pinned oasgen-provider 1.18.0 ([release](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.18.0)), from 1.17.0, to be released as chart 0.30.0. The `krateo.io/requires-*` floors stay `>= 1.16.0`.
- Source-read, compare 1.17.0...1.18.0 (3 commits, 7 files): one runtime change. A write the rest-dynamic-controller
  sends that fails at the network level no longer puts the full request URL in its audit record's message. Upstream
  says releases 0.41.0 to 1.17.0 are affected. The other two commits change upstream documentation only (`docs/log.md`
  and the README pin).
- Source-read: the `oasgen-provider` and `oasgen-provider-crds` charts differ between 1.17.0 and 1.18.0 only in version
  metadata. No chart change and no special order: CRDs chart, then provider, then chart 0.30.0.
- Not fixed in 1.18.0: the `TeamProject` same-name rename notice (oasgen-provider#1314). The known issue stays.
- Live regression 1.17.0 to 1.18.0 with chart 0.29.0 (local kind cluster, Kubernetes 1.36, 2026-12-22): 25 of 25
  RestDefinitions regenerated by 1.18.0; a `GitRepository` created on 1.17.0 stayed `Ready` with the same id; 12 suites,
  194 checks passed, 0 failed; an `rdc.env` add and remove rolled 25 of 25 controllers both times. The audit-message change
  was not exercised.
- `Run` with a build agent, measured for the first time (#82): a pipeline on `ubuntu-latest` reached `completed`/`succeeded`
  on the resource and in Azure DevOps, run by a Microsoft-hosted agent, with one run per resource; an agentless control passed.
- Checks and environments (#85), measured with running controllers: deleting the four checks before their environment leaves
  nothing stuck; the reverse order still leaves all four stuck with the 403, and the documented recovery cleared them.
- `rdc.env` rollout known issue: 14 more changes on 1.16.0 (a 42-hour soak, #106) had no miss, so the count on 1.16.0 is 1 in 22;
  4 changes on 1.17.0 and 2 on 1.18.0 had none. The cause is still not known.
- Runbook checked against the 1.17.0...1.18.0 diff (source-read): no reason or message it quotes is in the diff.
- Added "Upgrading oasgen-provider to 1.18.0" to usage.

## 2026-12-21 — docs: scope and install version (no release)

- State the scope: Azure DevOps Services only; self-hosted Azure DevOps Server is not supported.
- The usage guide's install commands named chart 0.22.0; they now name 0.29.0.
- The README listed variable groups, teams and users, which are not kinds of this chart.

## 2026-12-21 — docs: bring index and llms.txt up to the 1.17.0 pin (no release)

- The index description named oasgen-provider 0.56.0, and the `llms.txt` lines for the usage guide and the runbook
  still described old versions. They now state the current pin (oasgen-provider 1.17.0, floor `>= 1.16.0`, chart 0.29.0).
  The `llms.txt` runbook line says which versions its thresholds were measured on (1.8.3 soak, carried unchanged).
  No other page changed.

## 2026-12-20 — docs: create-only fields, measured on 1.17.0 (no release)

- Added "Create-only fields (measured)" to the usage guide, closing #91. Editing `TeamProject.capabilities`,
  `GitRepository.parentRepository`, `PullRequest.sourceRefName` or `PullRequest.targetRefName` after creation is
  reported (`Ready=False`, `SpecChangeOutsideCompareScope`, field named in the message, no Event naming it) and not applied;
  the Azure DevOps value is unchanged (oasgen-provider 1.17.0, chart 0.29.0; the other three also on 1.11.0 and
  1.16.0). `parentRepository` is new on 1.17.0: the drift report comes from the controller's applied-spec digest,
  because the chart's `get` verb does not send `includeParent`. To change one of these fields, create a new resource.

## 2026-12-20 — docs: TeamProject update sends a same-name rename (no release)

- Added the measured known issue: every `TeamProject` update carries the unchanged `name`, which Azure DevOps
  logs as a rename to the same name (audit events, and a "renamed" email to project members). A description-only
  PATCH sends no rename event. Cause: oasgen-provider sends the whole spec (measured on 1.16.0; 1.17.0 from source), with no option to
  omit unchanged fields; a general option has been requested upstream. The chart keeps `name` in the update, so renames through `spec.name` are still sent (not measured).

## 2026-12-19 — oasgen-provider 1.17.0 (chart 0.29.0)

- Pinned oasgen-provider 1.17.0 ([release](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.17.0)), from 1.16.0, to be released as chart 0.29.0. The `krateo.io/requires-*` floors stay `>= 1.16.0`.
- Live regression 1.16.0 to 1.17.0 with chart 0.28.1 (disposable GKE cluster, Kubernetes 1.36, 2026-12-19) passed: every
  RestDefinition was regenerated by 1.17.0; a resource created on 1.16.0 stayed `Ready` with the same Azure DevOps id;
  all suites passed (194 checks, 0 failures); the `rdc.env` rollout check rolled 25 of 25 controllers on both changes;
  a Secret-name-only change restarted no controller.
- The oasgen-provider `helm/` directory (CRDs, values, RBAC) is unchanged between 1.16.0 and 1.17.0 (compare API: 0 helm
  files; control 1.11.0 to 1.16.0: 2). So no chart change and no special order: CRDs chart, then provider, then chart 0.29.0.
- 1.17.0 contains the upstream fix for oasgen-provider issue 1302 (a declined create is no longer reported as
  converged). The regression did not exercise it: no resource was in that state.
- Issue 508 (a lookup cannot send `api-version`, `Queue` pool name) is still open upstream; the `Queue` comment and known
  issue stay measured on 1.16.0 and were not re-measured on 1.17.0.
- Runbook checked against the 1.16.0...1.17.0 diff (21 files): none defines a reason or message it quotes; `ready-reasons.json`
  changed only its `_inheritedFrom` tag.
- 1.17.0's two feature changes (an `x-kubernetes-map-type` declared in an OpenAPI document reaching the generated CRD, and atomic maps treating unnamed remote keys as drift) apply only to documents that declare `x-kubernetes-map-type`. None of the chart's 25 OpenAPI documents does (grep: 0 hits; control: the `x-ms-` extensions hit all 25), so both are inert for this chart and the floors stay `>= 1.16.0`. Enforced by a CI check (`hack/check-no-map-type.sh`, job `no-map-type`).
- Added "Upgrading oasgen-provider to 1.17.0" to usage.

## 2026-12-19 — docs: delete checks before their Environment (no release)

- Added the measured known issue: deleting an `Environment` before its checks makes Azure DevOps answer 403
  (not 404) for those checks, so their CRs stay stuck on `Deleting` with the finalizer held.
- Documented the avoidance (delete the check CRs, wait, then the `Environment`) and the manual recovery
  (finalizer removal only after the environment's own GET returns 404), in usage and the runbook.

## 2026-12-19 — docs: `rdc.env` rollout re-measured (no release)

- The known issue "a controller can miss a rollout after an `rdc.env` change" was re-measured on
  oasgen-provider 1.16.0 (chart 0.28.0): 6 further changes, 25 of 25 controllers rolled each time; overall 1
  miss in 8 changes, cause still unknown.
- Added the measured check (Deployment `metadata.generation` advances by 2 on a healthy change, by 1 with no
  new ReplicaSet on the miss) and renamed the usage heading to "(measured: 1 in 8 changes)".

## 2026-12-19 — chart 0.28.1 (annotation only)

Released 2026-12-19 as chart 0.28.1.

- Both charts (`chart` and `config-chart`) now declare the oasgen-provider 1.16.0 floor as
  `krateo.io/requires-oasgen-provider` and `krateo.io/requires-oasgen-provider-crd` (`>= 1.16.0`), each with a
  `-reason` sibling. The Krateo installer's floor gate reads these and refuses a wrong-order install itself,
  instead of leaving the API server to reject the `PullRequest` RestDefinition.
- No template or values change. This chart is not an installer component yet, so today the annotations are a
  machine-readable record of the rule that was previously only in `docs/usage.md`.
- The config chart keeps the floor too: its `<Kind>Configuration` objects exist only after oasgen-provider
  has processed this chart's RestDefinitions.

## Unreleased — shared workflows 3.10.2, pinned-uses 1.15.2

- Moved the four `krateo-platformops/.github` reusable-workflow pins from 3.8.1 (`b963a32a…`) to 3.10.2
  (`2be040f3…`, a lightweight tag), and `krateo-blueprints/charts` `pinned-uses.yaml` from 1.15.0
  (`bc8cda33…`) to 1.15.2 (`b93c2a34…`), via Dependabot #97–#101.
- Ancestry: both compares from our old pin to the new tag read `status=ahead`, `behind_by=0` (28 and 16
  commits).
- Caller review of 3.8.1 to 3.10.2: `lint-docs.yaml`, `release-notes.yaml` and `security.yml` are
  byte-identical (same blob SHAs). `release-oci.yaml` keeps the same `workflow_call` inputs and secret
  (`charts_publish_token`); its body changes are internal: nested pins for chart-images, release-preflight,
  index-gate and publish-chart moved to newer main commits, an internal env var was renamed, the non-auto
  index artifact is now named `release-oci-index-<channel>`, and comments were added. No caller change
  needed.
- `pinned-uses` 1.15.2 ran green on its PR and on main (7792c55).
- Not yet exercised: release-oci and release-notes run only on a tag, so they are verified on the first tag
  after this merges.
- The prose in `release-oci.yaml` no longer names a version, so a Dependabot bump cannot leave it stale.

## Unreleased — operator runbook and alerts

- Added [runbook](runbook.md)
  ([#84](https://github.com/krateo-blueprints/azuredevops-provider-kog/issues/84)): alerts for
  controller restarts, `Ready=False` by reason and duration, Warning events by reason and
  controller `ERROR` and REST errors, each with its baseline and how the threshold was derived
  (61.8 h clean window of the soak, chart 0.26.0 on oasgen-provider 1.8.3, 19 of 25 kinds); a step
  for every `Ready` and `Synced` reason in oasgen-provider 1.8.3's table (that tag has
  `docs/rdc-ready-reasons.md` and `ready-reasons.json`, not `docs/ready-reasons.md`), linking the
  measured remedies in `usage.md` and marking those not measured. No metric exists for CR
  conditions, events or logs in what the soak read, so those alerts are `kubectl` queries. The 13
  container restarts in one 3.5-minute window have an unknown cause and the runbook says so. Docs
  only: no chart or pin change.

## Unreleased — rdc.resources recommendation

- Added "Resource requests and limits for the controllers" to `usage.md`
  ([#81](https://github.com/krateo-blueprints/azuredevops-provider-kog/issues/81)): a recommended
  chart-wide `rdc.resources` for the generated controllers (memory request 24Mi and limit 96Mi, CPU
  request 20m, no CPU limit), derived from 61.8 h of `kubectl top` readings on oasgen-provider 1.8.3
  (controller peak 21 MiB and 18 m, sampled every ~300 s, so a lower bound). The soak deployed 19 of
  the chart's 25 kinds; `CheckApproval`, `CheckRequiredTemplate`, `PullRequest`, `Queue`, `Run` and
  `ServiceEndpointServicePrincipal` were not measured. It lists what the soak does not cover. Docs only: no chart or pin change, the
  defaults stay unset.

## Unreleased — orphaned-object risk documented

- Corrected the `Run` RestDefinition comment in `chart/templates/rd-run.yaml`: it said a lost create
  response is "triggered again on the next reconcile", which contradicts the measured 0.76.0 entry in
  `usage.md` ([oasgen-provider#747](https://github.com/krateo-platformops/oasgen-provider/issues/747):
  not sent again). Comment only: no behaviour change.
- Added "Kinds that can leave an object behind in Azure DevOps" to `usage.md`: the six kinds
  (`CheckTask`, `GitPush`, `PolicyBuildValidation`, `PolicyRequiredReviewers`, `PolicyStatus`, `Run`)
  that oasgen-provider 1.10.0 flags with `ObserveAddressedByCreatePopulatedStatus`
  ([oasgen-provider#1184](https://github.com/krateo-platformops/oasgen-provider/issues/1184)), the
  failure sequence read from the controller source (one orphan, not a duplicate per retry), how to
  spot it, and cleanup per kind. Docs only: no chart or pin change, nothing run against a live
  cluster for this entry.

## Unreleased — shared workflows 3.8.1

- Moved the four `krateo-platformops/.github` reusable-workflow pins from 3.7.0 (`97f35327…`) to 3.8.1
  (`b963a32a…`; the annotated tag 3.8.1 points at the same commit as 3.8.0). Closes #83.
- Caller review of 3.7.0 to 3.8.1 (two commits): only `release-oci.yaml` changed among the four reusables we
  call, and only in its body (the `values_schema_strip` step now runs through a pinned action instead of an
  inline heredoc). The `workflow_call` inputs, secrets and permissions are unchanged, so no caller change was
  needed. `lint-docs.yaml`, `release-notes.yaml` and `security.yml` are byte-identical.
- Not yet exercised: release-oci and release-notes run only on a tag, so they are verified on the first tag
  after this merges.

## 2026-12-19 — oasgen-provider 1.16.0 (chart 0.28.0)

- Pinned oasgen-provider 1.16.0 ([release](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.16.0)), from 1.11.0.
- `PullRequest` findby now declares `pagination` of type `offsetLimit` (`$skip` from 0, `$top` 100,
  `endsOnEmptyPage`, `maxPages` 100), silencing `FindByPaginationNotDeclared`. Static render with the 1.16.0
  `oasgen-render` image: 65 warnings without the block (the warning fires on `PullRequest` only), 64 with it.
- Known issue added to usage: `Queue` created by pool name fails today (oasgen-provider#508); the related #1302 stall is fixed upstream after 1.16.0 (f441413, oasgen-provider#1307) and not expected to coexist with #508 in a release (static reading and reasoning, not measured).
- Measured (disposable GKE cluster, 2026-12-19): chart 0.28.0 on oasgen-provider 1.11.0 fails at install, the API server rejecting `PullRequest` `pagination.type` `offsetLimit` (supported: `continuationToken`, `pageNumber`). Order: `oasgen-provider-crds` then `oasgen-provider` to 1.16.0 on chart 0.27.0, then chart and config chart to 0.28.0.
- Released 2026-12-19 as chart 0.28.0.
- Live regression 1.11.0 to 1.16.0 (disposable GKE cluster, Kubernetes 1.36, 2026-12-19): chart 0.27.0 on 1.11.0 had
  25 of 25 RestDefinitions `Ready`; after the CRDs and provider moved to 1.16.0 (chart still 0.27.0) all 25
  regenerated with the 1.16.0 build stamp; chart and config chart 0.27.0 to 0.28.0 changed exactly 1 spec
  (`PullRequest`) and all 25 regenerated and were `Ready`. Check-build 25 of 25, 0 reconciler errors, 0 provider
  restarts. A `GitRepository` created on 1.11.0 stayed `Ready` with the same id across both upgrades.
- Live suites 12/12: 194 passed, 0 failed. Status-write refusal control matched; update-prune events (#972) 0, control
  OK; boot control 25 of 25; `observedGeneration` passed on all 17 kinds with a converged CR.
- `PullRequest` pagination: with 92 pull requests every `$skip` below 92 returned items and every `$skip` of 92 or more
  none; control passed (`$top=1` at `$skip` 0, 1, 46 matched the list order). `$skip`/`$top` honoured, no cap seen up to 92.
- `Queue` by `spec.pool.name` (#508), measured: fails loudly (`Ready=False`/`Creating`, `Synced=False`/`ReconcileError`,
  `missing query parameter: api-version`); `external-create-failed` set, `external-create-not-requested` never set (18 of 18
  samples over 5 min); no queue created; a control `Queue` with `spec.pool.id` was created. Remedy unchanged.
- #91 create-only edits: `TeamProject.capabilities`, `PullRequest.sourceRefName` and `PullRequest.targetRefName` are reported
  (`Ready=False/SpecChangeOutsideCompareScope`), vendor unchanged, as on 1.11.0. `GitRepository.parentRepository` not measured
  (the fork exists, but the probe did not ask for `includeParent=true`); next run.
- unstructured-runtime#191: Azure DevOps again refused a second same-name service connection (HTTP 409,
  `DuplicateServiceConnectionException`), leaving 1.
- Arm A (#588, a Secret-name-only change): the controller did not restart, in both passes, as on 1.11.0.
- Known issue, observed once (n=1), reported upstream: after adding and then removing an `rdc.env` entry, all 25 ConfigMaps
  changed; on the first change 24 of 25 Deployments rolled and the `CheckRequiredTemplate` one did not (generation advanced,
  no new ReplicaSet) until the second change; the second rolled 25 of 25. On 1.11.0 both rolled 25 of 25. Cause not known.
  Remedy: check the rollouts and `kubectl rollout restart deploy/<controller>` for any that did not roll.
- Not measured: unpaged `findby` list sizes (#1240; the check needs at least 2 environments and there were 0, so see the 1.11.0
  entry), the #1203 ORPHANED race (not exercised; no CR lost the race in 5 trials, not a pass; see the 1.11.0 entry), timing
  baselines.

## 2026-12-17 — oasgen-provider 1.11.0 (chart 0.27.0)

- Pinned oasgen-provider 1.11.0 ([release](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.11.0)), from 1.8.3.
- Static render (1.11.0 `oasgen-render` by digest `sha256:45178a3d…`, 1.10.0 as control): render-check
  exits 0, 0 of 50 CRDs differ, 62 warnings identical to 1.10.0; new detector
  `ObserveAddressedWithoutRecoveryRoute` 0 findings (planted control fires); `findby` audit 0 of 77.
- The controller's log and Event text for a failed post-create status write changes
  (oasgen-provider issue 1203); `usage.md` gives the 1.8.3 and 1.11.0 texts.
- `runbook.md` reviewed against the 1.11.0 source (not a cluster). Replaced or extended 1.8.3 text:
  the verdict source (1.8.3 `ready-reasons.json`; 1.11.0 `ready-reasons.md`, the JSON no longer carries
  `verdict` or `terminal`); the reason set (no `Ready` reason added or removed; 18 runtime reasons moved to
  `_inheritedFrom`; added `Synced/CreateFailed` and the `UpdateBodyComplete` type with four reasons); the
  `terminal` classification of `CreateRefusedPersistently` (false at 1.8.3, true at 1.11.0, a classification
  change only, no behaviour claim); the orphaned-object Warning Event text (1.8.3 text kept, 1.11.0 text added
  as read from source). A1 to A9 and the `rdc.resources` figures stay as measured on 1.8.3: the 1.11.0
  regression was functional, not a soak, so they were not re-derived.
- Live regression 1.8.3 to 1.11.0 (kind cluster, Kubernetes 1.36, 2026-12-17; upgrade on chart 0.27.0):
  the upgrade regenerated all 25 RestDefinitions (`generatorBuild` `1.11.0-a4f7b9b6…` on 25 of 25);
  live suites 12/12, 194 checks, 0 failures; 0 refused status writes and 0 update-prune events; arm A
  (a Secret-name-only change, issue 588) did not roll a controller and arm B rolled 25 of 25 on both
  flips; all 25 controllers logged the boot lines with 0 restarts.
- #1203 race arm (M7) passed 5 of 5 on `PolicyStatus`: the 1.11.0 Event text, the ORPHANED log line,
  `Ready=False/NoIdentifierRecorded` and exactly 1 policy at Azure DevOps each.
- #91 create-only edits (M8): `TeamProject.capabilities`, `PullRequest.sourceRefName` and
  `PullRequest.targetRefName` are reported (`Ready=False/SpecChangeOutsideCompareScope`, field named in
  the `Ready` message) and not applied; Azure DevOps unchanged. `GitRepository.parentRepository` was
  not measured (the vendor probe failed).
- unstructured-runtime#191 (duplicate Create after recovering an interrupted create): Azure DevOps refuses a second service connection with the same name (HTTP 409,
  `DuplicateServiceConnectionException`), so a duplicate create cannot make two of the same name.
- #1240 (M9): none of the 11 unpaged `findby` lists was observed to split, on lists of 0 to 10 items;
  the known-issues entry in the overview states the hazard and the size caveat. `PullRequest` `$skip`
  (M10) has no formal verdict: its control used a list that pages by continuation token and ignores
  `$skip`. The sweep itself returned 1 item at `$skip=88` and none at 89 of 89, which is consistent
  with `$skip` being honoured (reasoned, not a verdict).
- `observedGeneration` was not measured (0 judgeable CRs). Teardown verified clean.

## 2026-12-05 — oasgen-provider 1.8.3 (chart 0.26.0)

- Pinned oasgen-provider 1.8.3 ([release](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.8.3)), from 1.8.2.
- Release verified: the harness `check-artifacts.sh 1.8.3` is GREEN 5/5 with identity (both images'
  `org.opencontainers.image.revision` = `253ff5ad…`, with a 1.8.2 control that reads `954ab2a9…`).
- Run 110 (upgrade 1.8.2 to 1.8.3 on chart 0.25.0, GKE, 2026-12-05): live suites 12/12, 194 checks;
  `generatorBuild` `1.8.3-253ff5ad…` on 25 of 25; P648, P846R, P843 and the #1067 first-drift message
  as on 1.8.2; no Ready reason that was not already seen on 1.8.2; teardown verified clean.
- Upgrade note: `kubectl get rr` and `kubectl get rc` no longer find the generated resources
  (oasgen-provider#1084; see the first section of the [1.8.3 release notes](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.8.3)).
  The categories on all 50 CRDs this chart generates change from `[<kind>, restresources, rr]` and
  `[<kind>, restconfigs, rc]` to `[restresources, rdr]` and `[restconfigs, rdc]`.
- Other 1.8.3 changes that can reach this chart:
  - oasgen-provider#1080: the spec-change assessment now also runs on the two observe paths that
    assumed the resource was up to date. On this chart only an observe that returns an empty body
    can reach it.
  - oasgen-provider#1092: a description fix for `oneOf`/`anyOf`; no change to this chart's CRDs.

## 2026-12-02 — oasgen-provider 1.8.2 (chart 0.25.0)

- Pinned oasgen-provider 1.8.2 (tag `954ab2a9`), from 1.8.1.
- Release verified three independent ways:
  - oasgen-provider's own sweep;
  - the harness `check-artifacts.sh 1.8.2`: GREEN 5/5 with identity: chart version/appVersion, and
    both images' `org.opencontainers.image.revision` = `954ab2a9…`, with a 1.8.1 control that reads
    `28b23023…`;
  - an independent enumeration of the org's 98 packages: exactly 5 belong to the release.
- Run 109 (upgrade 1.8.1 to 1.8.2 on chart 0.24.0, GKE, 2026-12-02): live suites 12/12, 194 checks;
  `generatorBuild` `1.8.2-954ab2a9…` on 25 of 25; P648, P846R and P843 as registered; teardown
  verified clean.
- The post-write confirmation's first-drift message (oasgen-provider#1067), measured on the suite's
  injected `CreateTag` drift: "…this check is not counted; no drift check has been counted yet
  (0 of 5)". Run 108 on 1.8.1 printed "…(drift check 0 of 5 stands)" on the same stimulus.
- A successful update no longer adds a Normal `ResourceUpdated` event (oasgen-provider#1071); the
  runtime's `UpdatedExternalResource` remains. UNMEASURED here as a count.
- Spec edit on `Queue` (run d1055b, 1.8.2): `Ready=False`/`SpecChangeNoUpdateVerb`, message
  "spec.authorizePipelines changed at generation 2 but this kind declares no update verb; revert the
  change or declare one in the RestDefinition". First seen 6 s after the edit, stable for 105
  samples. `observedGeneration` stayed 1 while unapplied and went to 3 on the revert, never 2. The
  revert cleared it in 7 s. Same as run d1055 on 1.8.1 (oasgen-provider#1050, fixed and still
  fixed).
- `observedGeneration` lag (run oglag2, 1.8.2): PASS, 2 of 2 judgeable, 0 never-closed.
- `Run` outcome (run runout1, 1.8.2, chart 0.24.0; agentless `pool: server` pipelines, which need no hosted parallelism in this org): `status.state` read `inProgress` with `result` empty from 6.5 s after the create; then `completed`/`succeeded` with `finishedDate` equal to Azure DevOps', 38.6 s after it; a run cancelled mid-way read `completed`/`canceled` 13.6 s after it; exactly 1 run per definition; the CR never contradicted Azure DevOps. `Ready` was `False`/`Creating` for the first ~10 s after `status.id` was set, then `True`: `Ready` means the run exists, not that it succeeded. Agent-based pipelines were not measured (no hosted parallelism granted in this org).
- `Pipeline` `process.yamlFilename`: Azure DevOps returns it (run 109: build definition 7 GET,
  `.process` keys `type`, `yamlFilename`; value `/azure-pipelines.yml`). The OAS GET model's
  omission is a schema gap only. That closes the census: no non-secret field on the 21 `updatable`
  kinds is sent but not returned.

## 2026-12-02 — oasgen-provider 1.8.1 (chart 0.24.0)

- Pinned oasgen-provider 1.8.1 (tag `28b23023`), from 1.6.0. 1.8.0 was skipped; it is retracted upstream (oasgen-provider `retracted-versions.yaml`, PR #1068: the post-write confirmation counted toward the drift budget, halving it), with 1.8.1 as the replacement.
- Release verified two ways: harness `check-artifacts.sh 1.8.1` GREEN 5/5 (controls: a
  never-published package answers 404; 1.8.0 GREEN), and oasgen-provider's own sweep (tag CI 30/0,
  release runs with jobs, appVersion 1.8.1, both images amd64+arm64).
- Run 108 (upgrade 1.6.0 to 1.8.1 on chart 0.23.0, GKE, 2026-12-01): live suites 12/12, 194 checks;
  `generatorBuild` `1.8.1-28b23023…` on 25 of 25; teardown verified clean. Probes P648, P846R and
  P843: as registered.
- `observedGeneration` lag: NOT MEASURED by the suites in runs 107 and 108 (their `GitPush` CRs now live less than the 420 s the check needs). Measured by a dedicated probe, run oglag1 (1.8.1): 2 `Group` CRs edited once (a real vendor PATCH), sampled 488 s after the edit; both judgeable, the lag closed before the first generation-2 sample (bound 240 s), 0 never-closed; PASS.
- Spec edits a kind cannot apply (oasgen-provider#1050, fixed by #1055 and #1061):
  - Run d1055 (1.8.1, `Queue`): `spec.authorizePipelines` edited after the baseline gave
    `Ready=False`/`SpecChangeNoUpdateVerb`, message "spec.authorizePipelines changed at generation 2
    but this kind declares no update verb; revert the change or declare one in the RestDefinition".
    First seen 2 s after the edit, stable for 111 samples. `Synced=True` throughout; 0 vendor
    updates. `observedGeneration` stayed 1 while the edit was unapplied (1.8.0 had stamped 2). The
    revert cleared it in 7 s (`observedGeneration` 3).
  - Run a1055 (edit made on 1.8.0, then upgraded in place to 1.8.1): the dropped edit became the
    baseline silently (0 of 124 samples). Reverting it then reported `SpecChangeNoUpdateVerb` within
    4 s. So an edit dropped before the upgrade is not reported.
- Post-write confirmation: since 1.8.0 an Observe runs about 5 s after each write. Runs 107 and 108:
  29 of 29 and 31 of 31 confirmations of real writes were already up to date. The one not-converged
  confirmation per run was the suite's deliberate out-of-band `CreateTag` drift on
  `RepositoryPermission`. On 1.8.1 it read "(checked after an update was issued and the difference
  has not converged yet; this check is not counted (drift check 0 of 5 stands))", and the drift was
  corrected at the next resync (#1057).
- Generator warnings: 53 on both 1.6.0 and 1.8.1, identical sets. The "findby can never match"
  warning (#483) is on 6 kinds. Run 108 adopted live with no duplicate on 5 of them (`Pipeline`,
  `CheckApproval`, `CheckExclusiveLock`, `Feed`, `Group`); `CheckRequiredTemplate` adoption is
  UNMEASURED.
- Lost create response on `Run` (lr108, 1.8.1): 8 trials, 3 with the POST cut. All 3 had 0 re-fires, exactly 1 run each and `Ready=False`/`CreateOutcomeUnanswerable` with "never will", and 0 reasons other than that. Writing `status.id` cleared 3 of 3 with no extra run. A fourth trial hit a natural `connection reset by peer` during the POST: no run was created, and the CR waited at `CreateOutcomeUnanswerable`. With no object to point at, the remedy is deleting the CR.
- caseFold (cf4, 1.8.1, chart 0.22.0): 39 of 39 checks as registered. A case-variant `Environment` and `Feed` updated and reached `Ready=True` 9.3 s after the update call, with 0 not-converged confirmations.
- Strand 140 arm A (s140f, 1.8.1): 7 of 7 as registered.
- Feed reuse with `conflictNotCreated` (fr6, 1.8.1, chart 0.22.0): a re-applied `Feed` whose name is in the recycle bin made 0 extra feeds (16 snapshots). After the purge it reached `Ready=True` with a new id in 158 s. The retry cadence is unchanged from 1.6.0 (fr4): 6 POSTs with backoff 1.5 to 16.5 s, then about 146 s to the next resync, 24 attempts in the hold. The probe's burst check (R3) reads DIFFERENT on both 1.6.0 and 1.8.1, because it needs a gap of at least 150 s; the cadence itself did not change.

## 2026-12-01 — oasgen-provider 1.6.0 (chart 0.23.0: Feed `conflictNotCreated`, `caseFold` on findby)

- Pinned oasgen-provider 1.6.0, from 1.4.0 (chart 0.23.0; the upgrade run was on chart 0.22.0). 1.6.0
  is oasgen-provider#1031 (`conflictNotCreated`) and #1030 (the corrected `ExistenceAnswerable`
  message); it changes no event counts. Image indexes: oasgen-provider `sha256:7e3df796…`,
  rest-dynamic-controller `sha256:5f634928…`.
- Run 106 (upgrade 1.4.0 to 1.6.0 on chart 0.22.0, GKE, 2026-11-30/12-01): live suites 12/12, 194
  checks; `generatorBuild` `1.6.0-f1229ad8…` on 25 of 25; `createOutcomeUnresolvedAfter=0` on 25 of
  25, 0 restarts; #972 prune events 0; `observedGeneration` PASS; 1599 distinct Events,
  `UnmodelledKeysPresent` 20, `UnmodelledKeysReplayed` 0, clamp marker `[truncated` 0.
- Lost create response on `Run` (lr106 and lr106b, 1.6.0): 16 trials, 5 with the POST cut, 0
  re-fired, every trial exactly 1 run, 5 of 5 cleared by writing `status.id`. The `Run` CRs stay at
  `CreateOutcomeUnknown` with "never will" and do not escalate; by design per the maintainers.
- Run cb1, a live install of this chart on 1.6.0: 25 of 25 RestDefinitions Ready; the `Feed` create
  `conflictNotCreated` and `identifierComparison: caseFold` on the 3 `findby` verbs read back from the
  live objects; exactly 1 and 3 holders.
- Feed known issue (oasgen-provider#1013) replaced by "Fixed in 0.23.0" (run fr4, 1.6.0, field
  patched live): a re-applied `Feed` whose name is reserved by the recycle bin is
  `Ready=False/Creating`, `Synced=False/ReconcileError` at +7 s, never `CreateOutcomeUnknown` (85
  samples), 0 extra feeds; after the purge it reached `Ready=True` in 128 s with no manual step.
  Cadence while reserved: a burst of 6 POSTs per resync, about 24 in 7 min (about 6 creates per 180 s resync, about 2 per minute per CR, indefinitely; tracked upstream as oasgen-provider#768, which measured the same shape against a 422; not fixed). Vendor facts (run f409a):
  409 body JSON of 379 bytes with a top-level `typeKey`; `errorCode` 0 in every response; identical
  under six `Accept-Language` values; the purge releases the name within 1 s; a case variant of a
  recycle-bin name also gets `FeedNotReleasedException`. A case variant of a LIVE feed gets
  `FeedNameAlreadyExistsException`, not matched.
- Case-only GitRepository known issue (oasgen-provider#1007) replaced by `caseFold` (runs cf1 on
  1.5.2, cf2 on 1.6.0): a case-variant CR adopts the object in 1 to 6 s, 0 creates, 0 updates over 2
  resyncs, vendor spelling kept; a name that differs by more than case is not adopted. The first
  update of any field renames the vendor object to the CR's spelling (measured on `Environment` and
  `Feed`); a case-only edit of `spec.name` renames at once (`GitRepository`). The fold postpones the
  rename; it does not prevent it. `Ready` shows `Updating` for about 2 to 2.5 min after (upstream,
  oasgen-provider#648 / unstructured-runtime#155).
- History kept from the replaced known issues. Case-only `GitRepository` (oasgen-provider 1.1.0,
  chart 0.19.0 and 0.20.0, 2026-11-29): the create was refused with 409
  `GitRepositoryNameAlreadyExistsException` and the CR stayed at `CreateOutcomeUnknown`; a plain
  delete did not complete; setting `spec.name` to the exact case adopted the repository 139 s later
  (`Ready=True`, no create); removing `krateo.io/external-create-pending` released a CR being deleted
  at once and kept the repository. Feed name reuse (oasgen-provider 1.3.0, chart 0.21.0, run
  freuse1): 1 create attempted, `CreateOutcomeUnknown` within about 12 s; after the purge the CR
  stayed stuck for 7 minutes with 0 creates; removing the annotation after the purge gave `Ready=True`
  in 16 s with 1 new feed. Not measured on that route: removing the annotation without purging, a
  plain delete of the stuck CR, how long Azure DevOps keeps a deleted feed, the web UI purge.
- Not changed: the unstructured-runtime#149 known issue.

## 2026-11-30 — Known issue added: a Feed deleted and re-applied with the same name

- Known issue added to usage: deleting a `Feed` CR sends the feed to Azure DevOps' feed recycle bin,
  which reserves its name. Re-applying the same name is refused with 409 and the CR stays at
  `Ready=False/CreateOutcomeUnknown` (tracked as oasgen-provider#1013). Waiting does not help: after the
  old feed was purged, the CR stayed stuck for 7 minutes and attempted 0 creates. Measured on
  oasgen-provider 1.3.0 (chart 0.21.0, run freuse1): purging the feed from the recycle bin (REST
  DELETE, 204), then removing `krateo.io/external-create-pending`, gave `Ready=True` in 16 s with 1
  new feed. Not measured: removing the annotation without purging, a plain delete of the stuck CR,
  how long Azure DevOps keeps a deleted feed, the web UI purge.

## 2026-11-30 — oasgen-provider 1.4.0 (RDC-only: unstructured-runtime v1.38.1; stranded creates escalate and a delete says why it waits)

- Pinned oasgen-provider 1.4.0 (commit ca6f903), from 1.3.0 (chart 0.22.0; the upgrade run was on
  chart 0.21.0). It is RDC-only: unstructured-runtime v1.38.1, oasgen-provider#1005 (an Event clamp),
  #1009 and #1010. Image indexes verified on GHCR: oasgen-provider `sha256:9c3d8301…` (amd64
  `1082d9f7f8d0…`), rest-dynamic-controller `sha256:74c01777…` (amd64 `ff6e7d0bf93b…`).
- Run 105 (2026-11-30, upgrade 1.3.0 to 1.4.0 on chart 0.21.0, GKE): live suites 12/12, 194 checks.
  Every controller's `Starting.` line prints `createOutcomeUnresolvedAfter=0` (0 means the runtime
  default of 15m). Pruned/Emptied announcements 0. `UnmodelledKeysPresent`: 20 announcements, each
  with its Event, and no re-announce on the carried-over CR. `UnmodelledKeysReplayed`: 0, because no
  kind in this chart declares update-verb `partialFields`. Event clamp marker `[truncated`: 0 hits
  over 1612 distinct Events. #972 prune events 0. `observedGeneration` PASS.
- Lost create response on `Run` (lr105, its own cluster after run 105, oasgen-provider 1.4.0): 6 of 8 trials had a POST time out, 0 re-fired, and every trial left exactly 1 run. The 6 triggered CRs stayed at `Ready=False/CreateOutcomeUnknown` (Synced: "…and never will…") and did not escalate: 28.5 to 36 min after `krateo.io/external-create-pending`, with the default bound, none showed `CreateOutcomeUnresolved` and the controller logged no escalation. Writing `status.id` cleared 6 of 6 (`Ready=True` after 2m52s to 2m57s, 0 more runs). Same shape as lr104 on 1.3.0.
- New 1.4.0 behaviour for a stranded CR (runs s140a and s140d on 1.4.0): a `GitRepository` (a kind with a `findby`)
  stranded at `CreateOutcomeUnknown` escalates after the 15m bound (measured 105 s after `pendingSince` plus the
  bound, within one 180 s resync), moves to `Ready=False/CreateOutcomeUnresolved` with a Warning event, and stayed
  there for the 300 s observed. Deleting a stranded CR
  gives `Ready=False/DeletionWaitsOnCreateOutcome` within about 6 s, with a log line and a Warning
  event; the finalizer is held and the deleting arm has no time bound (held 300 s, vendor object
  unchanged). Removing `krateo.io/external-create-pending` while deleting released the CR in 1 s and
  kept the vendor object. Inside a core-provider composition (core-provider 2.13.148) the parent
  read as failed while the child was stuck; deleting it showed `Ready=False/Deleting` with "waiting
  for N managed child(ren)…", and after the 5m grace the parent emitted `ChildTeardownAbandoned` and
  was gone while the child stayed held.
- New known issue, unstructured-runtime#149 (open, no fix in progress): when a CR is adopted or
  recovered and that pass is dispatched as Observe, drift found in it is not followed by an
  immediate Update; it is applied on the next resync, so the delay is bounded by one
  `resyncInterval` (180 s by default). A latency defect, not a strand. 103.2 s in one run (run s140c: an `Environment` adopted on oasgen-provider 1.4.0; the Update came on the next resync, identified by its work item's `queuedAt`).
- Docs correction: in usage, "a stranded CR can now be deleted with a plain `kubectl delete`" is now
  scoped to 0.86.0. 0.85.2 was never measured for this, and upstream's per-tag count shows the marking
  first appears in 0.86.0.

## 2026-11-30 — oasgen-provider 1.3.0 (observedGeneration written; startup grace-period line)

- Pinned oasgen-provider 1.3.0, from 1.1.0 in one step (chart 0.21.0), measured on a disposable GKE
  cluster with released images only (2026-11-29/30). This chart did not pin 1.2.0; 1.2.0 was not
  measured end to end. `generatorBuild` 1.3.0-45407236 on 25 of 25 RestDefinitions, 0 `Updated
  RestDefinition`, 0 provider restarts, 0 check-digest failures. Live suites 12/12, 194 checks, 0
  failures; 0 refused status writes in 25 of 25 controller logs.
- **`status.observedGeneration` (new in 1.3.0):** written once an observe finds the CR up to date;
  absent on a CR that has never converged, which is correct. Present on all 16 kinds that had a
  converged CR in the suites. Whether it catches up within two resyncs of a spec change could be
  judged on only 2 CRs (`GitPush`), the only ones that lived that long after their last spec change;
  it did on both.
- **Startup (from 1.2.0):** every controller logs one `Create-recovery grace period` line with
  `window=0s` and `zeroMeansRuntimeDefault=true` (25 of 25 logs). This chart sets no grace-period
  value, so the runtime default applies.
- Update-path prune Events (#972): 0 Events and 0 log lines over the suites (control OK, 1606
  distinct Events read). `UnmodelledKeysPresent`: 20 announcements, each with its Event, on the same
  12 CRs as on 1.1.0; 0 Events rejected by the API server.
- Unchanged from 1.1.0, measured on 1.3.0: stranded `GitPush` (#119) deletes in 1 s; `validDuration`
  720 and 90.5 no drift over 400 s (#922); `GitRepository` Ready median 18 s, max 19 s, n=3 (#648);
  `ExistenceAnswerable` on exactly the six kinds (#867); `Group` findby guard (#789);
  `CreateRefusedPersistently` (#846) and 4 of 4 recovered after a controller kill; 2 replicas 25 of
  25 steady (#843). Lost create response on `Run`: 6 of 8 trials had a POST time out, 0 re-fired, 6
  of 6 remedied by patching `status.id`.
- Upstream, checked on GitHub 2026-11-30: oasgen-provider#901 and #648 open; unstructured-runtime#137
  closed. The case-only `GitRepository` name known issue was measured on 1.1.0 and not re-measured on
  1.3.0; tracked as oasgen-provider#1007 (open).

## 2026-11-29 — oasgen-provider 1.1.0 (update-path prune Events; nothing pruned on this chart)

- Pinned oasgen-provider 1.1.0, from 1.0.0 (chart 0.20.0; the runs upgraded on chart 0.19.0), measured on disposable GKE clusters with
  released artifacts only (runs 102 and 103b; every teardown verified clean). Run 102: all 25
  RestDefinitions regenerated (`generatorBuild` 1.1.0-b932c9bd), live suites 12/12, 194 checks, 0
  refused status writes.
- **oasgen-provider#972 (new Events `UpdateBodyPruned`, `UpdateBodyObjectEmptied`):** run 103b
  (12/12, 194 checks, with an event watch): 0 announced and 0 emitted over the whole suite phase,
  across 25 of 25 controller logs; no Event was rejected. A static census of this chart on 1.1.0:
  21 of 25 kinds have an update verb, and 0 fields are pruned or emptied on any of them, so the
  recursive update-body prune (#963, kept in 1.1.0) drops nothing from this chart's updates.
  oasgen-provider 1.0.1 is retracted upstream; do not use it.
- **oasgen-provider#648:** the delay was fixed in 0.99.0; the upstream issue stays open on whether
  15 s is the right hint for a create. A new `GitRepository` was Ready in 18 s, 3 of 3, on both
  1.0.0 and 1.1.0.
- **oasgen-provider#901 still open:** its fix is held upstream on unstructured-runtime#137; a
  clearer report for the stuck state is being designed in unstructured-runtime#140. `GitRepository`
  cannot use the opt-in `absenceIsAuthoritative` (#987), because Azure DevOps lets a repository be
  renamed and the lookup matches on `name`. 1.1.0 shortens the existence-check message (#967); this
  chart has not yet measured a stuck CR of a kind with a `findby` on 1.1.0.
- **Known issue for old charts (oasgen-provider#994):** chart 0.3.0 to 0.12.0 can delete a different
  check on `CheckApproval` and `CheckRequiredTemplate`; no occurrence is known. Upgrade to 0.13.0 or
  later. Documented in usage.
- Unchanged from 1.0.0: P846/P846R (refused create and controller restart, 4 of 4 recovered); P119
  (a `GitPush` whose existence check can never answer; plain delete completes in 1 s); #927
  (fractional `validDuration`, no drift over 400 s); P789 (two `Group`s with one `displayName` are
  refused, not adopted). Controller readiness with 2 replicas (#843): 25 of 25 steady, 0 of 800
  samples unreachable.
- Lost create response on `Run` (lr102, its own cluster after run 102): 4 of the 8 POSTs were cut and none was re-sent; every trial left exactly 1 run. The 3 CRs
  that stayed at `CreateOutcomeUnknown` were cleared by writing `status.id`.

## 2026-11-29 — Known issue added: a GitRepository name that differs only in case

- Known issue added to usage: a `GitRepository` whose `spec.name` differs only in case from an
  existing repository does not adopt it (oasgen-provider#1007, open: `findby` compares names
  exactly). Azure DevOps refuses the create with 409 TF400948; the CR stays at
  `Ready=False/CreateOutcomeUnknown` and a plain delete waits. Measured on oasgen-provider 1.1.0
  (chart 0.19.0 and 0.20.0): setting `spec.name` to the exact case adopted it at the next resync
  (`Ready=True`, 139 s, no create); on a delete, removing `krateo.io/external-create-pending` released it in 0 s and kept
  the repository. Other `findby` kinds not measured.

## 2026-11-28 — oasgen-provider 1.0.0 (Ready in about 15 s after a create)

- Pinned oasgen-provider 1.0.0, from 0.96.0, in one step (chart 0.19.0), measured on a disposable
  GKE cluster with released artifacts only (run 100; teardown verified clean). The upgrade
  regenerated all 25 RestDefinitions (`status.generatorBuild` stamped 25 of 25), and a carried
  `GitRepository` kept its Azure DevOps id. Live suites: 12/12, 194 checks, 0 failed. The API server
  refused 0 status writes across all 25 controllers.
- **oasgen-provider#648 fixed (0.99.0):** a new `GitRepository` reached `Ready=True` 18 seconds
  after creation, 3 of 3 (its Azure DevOps id was set after 3 seconds). On 0.96.0 in the same run,
  before the upgrade, it took 112, 180 and 180 seconds, because `Ready` waited for the next periodic
  resync (3 minutes). Expect `Ready` about 15 to 25 seconds after a create.
- **oasgen-provider#919 fixed (0.98.0, unstructured-runtime v1.34.0):** before retrying a create
  that was refused, the controller runs an existence check. For this chart's kinds with a
  `findby`, a listing that finds no match is not proof of absence, so the check adopts a match or
  the create is retried as before. Measured on 0.98.0 (2026-11-28) on a refused `GitRepository`:
  every retried create was preceded by an existence check, and each check logged that absence cannot
  be confirmed (a `findby` listing with no match is not proof of absence); none adopted, none found
  it definitely absent. Azure DevOps refuses a second object for every such kind, so
  nothing duplicates.
- **oasgen-provider#922, #927:** a 90.5 and a 720 `validDuration` `PolicyBuildValidation` stayed
  `Ready` with no drift over 400 seconds.
- **oasgen-provider#901 still open** (planned for oasgen-provider 1.1.0). New in the known issue: a
  CR stuck at `CreateOutcomeUnknown` emits no Warning event, because the API server refuses the
  event for exceeding its 1024-character message limit (oasgen-provider#967); recognise it from the
  `Ready` condition.
- **0.97.0 (#943):** the oasgen-provider manager logs at debug level only when
  `OASGEN_PROVIDER_DEBUG` is set (default off). The generated controllers' switch is unchanged
  (`REST_CONTROLLER_DEBUG`).
- Unchanged and re-measured on 1.0.0:
  - The controller-restart trials recovered 4 of 4, with a passing control.
  - Two replicas per controller: 25 of 25 steady, 0 of 800 readiness samples unreachable.
  - A stranded `GitPush` deletes with a plain delete.
  - The refused-create probe reaches `CreateRefusedPersistently`, all 4 checks.
  - The manual remedy for a stuck CR, and the duplicate-match block.
  - A lost create response on `Run`: 8 trials each created exactly 1 run, but 0 of 8 POSTs were
    actually cut by the shortened timeout, so this run adds no lost-response evidence beyond 0.96.0
    (7 of 7 not re-sent) and 0.98.0 (2 of 2 not re-sent).
- Tested on the way and not pinned: 0.97.0, 0.98.0 and 0.99.0. oasgen-provider 1.0.1 was
  retracted (use 1.0.0); do not install it: its recursive prune of the update request body (#963)
  silently stops sending a nested field the update schema omits.

## 2026-11-26 — oasgen-provider 0.96.0 (fractions converge; the refused-create clock survives a failed read)

- Pinned oasgen-provider 0.96.0, from 0.91.1, in one step. The upgrade regenerated all 25
  RestDefinitions (`0.96.0-5074299…`) with no reconciler error, and a carried `GitRepository` kept
  its id. Live suites: 12/12, 194 checks. 718 `Ready` conditions sampled, all with a reason. The API
  server refused 0 status writes over the suites, read from all 25 controller logs.
- **oasgen-provider#927 fixed (0.94.0):** a fractional `PolicyBuildValidation` `validDuration`
  (90.5) is `Ready`, with Azure DevOps holding 90.5 and no further update. Measured on 0.94.0 and
  0.96.0. On 0.92.0 and 0.93.0 it never converged; this chart skipped both.
- **oasgen-provider#929 fixed (0.96.0):** the same deliberately failed read that restarted the hour
  on 0.91.1 left `CreateRefusedPersistently` back 4 seconds later, counting from the first refusal
  (the `krateo.io/create-refused-since` annotation). `Ready` still turns `Unknown` for a moment, so
  `lastTransitionTime` still moves.
- **RestDefinition conditions (0.95.0, provider-runtime v1.21.1):** `ManagementPolicyValid` is gone,
  and an invalid management-policy annotation would now show as `Synced=False` on the
  RestDefinition. Measured on 0.96.0: all 25 `Ready=True` and `Synced=True`.
- **oasgen-provider#901 measured again on 0.96.0:** a refused `GitRepository` got stuck by itself
  after a connection reset, 33 minutes after its first refusal. Still open, as is #919.
- Unchanged and re-measured on 0.96.0:
  - `ExistenceAnswerable=False` on exactly the six kinds.
  - A stranded `GitPush` deletes in 1 s.
  - Duplicate `findby` matches are refused.
  - Both replicas stay Ready.
  - The controller-restart trials recovered 4 of 4, with a passing control.
  - A lost create response on `Run`: 7 trials lost the response, 0 re-sent, 7 of 7 cleared by
    writing `status.id`.
- Tested on the way and not pinned: 0.94.0 (all rows as above, the same day) and 0.95.0 (a run
  stopped at its start, when 0.96.0 was announced). 0.97.0 was released during the 0.96.0 tests and
  is not measured yet.

## 2026-11-25 — the release runs on release-oci 2.1.0

- `release-oci.yaml` calls the shared `release-oci.yaml` 2.1.0 (from 2.0.0), with the same inputs,
  secret and permissions. 2.1.0 indexes every chart of the release, including one skipped at the
  push as already published, so re-running a release whose index step failed finishes it. On 2.0.0
  that re-run showed green and left the chart out of the index.
- 2.2.0 is not adopted: it adds pre-releases for charts that are never indexed, and moves its
  publisher pin to charts 1.11.0, whose index path had not yet run a release end to end.

## 2026-11-25 — 0.92.0 not pinned; a known issue for `CreateRefusedPersistently`

- oasgen-provider 0.92.0 was tested and is not pinned; the chart stays on 0.91.1. The 12 live suites
  passed (194 checks), and the other probes and the `Run` lost-response trials matched 0.91.1.
  But `PolicyBuildValidation`'s `settings.validDuration` becomes a `number` there (#922), and a
  fraction such as 90.5, which 0.91.1 refuses at apply, is accepted and never converges
  (oasgen-provider#927): the controller reads it from the CR as 90 while Azure DevOps holds 90.5,
  updates it four times, then reports `DriftNotConverging`. `Ready` never became `True`.
- **New known issue, oasgen-provider#929:** one failed read of the resource restarts the hour before
  `CreateRefusedPersistently`. Seen after a 503 in the 0.92.0 regression run, then reproduced on
  0.91.1 and 0.92.0 by failing one read on purpose. See
  [usage](./usage.md#fixed-in-0960-one-failed-read-no-longer-restarts-the-hour-before-createrefusedpersistently).

## 2026-11-24 — oasgen-provider 0.91.1 (a clearer message for a stuck create; two known issues measured further)

- Pinned oasgen-provider 0.91.1, from 0.90.0 (0.91.0 published no charts and is retracted). The
  upgrade regenerated all 25 RestDefinitions (`0.91.1-4e27614f…`) with no reconciler error, and a
  carried `GitRepository` kept its id. Live suites: 12/12, 194 checks. 744 `Ready` conditions
  sampled, all with a reason.
- **oasgen-provider#901, measured further on 0.91.1:** a new CR got stuck by itself, 3.6 seconds
  after its first create attempt (`connection reset by peer`). A stuck CR put into that state by
  hand, with a name Azure DevOps accepts, was released 3 seconds after removing
  `krateo.io/external-create-pending`, and nothing was created. The new message says what removing
  the annotation does.
- **oasgen-provider#919 documented:** refused creates are retried without a lookup. Sending each
  create twice, Azure DevOps kept one object for all 15 kinds with a `findby`. The expectation
  recorded before the test, that the check kinds would duplicate, was wrong.
- The controller-restart trials recovered 4 of 4 again but are void on 0.91.1: their control was
  the CR that got stuck by itself. 0.90.0's 4 of 4 stand.
- The regression's check for leftover CRs between suites had not worked since 2026-11-22 (a list it
  needed was lost when the harness moved, and it read that as "none"). That covers the evidence
  for charts 0.15.0, 0.16.0 and this one. Reconstructed from the status samples, the only CR alive
  at each suite start was the one the refused-create probe keeps on purpose; the sampler does not
  report a failed listing for one kind, so this is strong evidence, not proof. The check now stops
  the run when it cannot list.
- Unchanged and re-measured:
  - `ExistenceAnswerable=False` on exactly the six kinds.
  - A stranded `GitPush` deletes in 1 s.
  - Duplicate `findby` matches are refused.
  - Both replicas stay Ready.
  - `CreateRefusedPersistently` arrives 1 h 1 min after the first refusal.
  - A lost create response on `Run`: 8 trials lost the response, 0 re-sent, 8 of 8 cleared by
    writing `status.id`.

## 2026-11-23 — the release runs on the shared release-oci 2.0.0

- `release-oci.yaml` now makes one call to krateo-platformops/.github `release-oci.yaml` 2.0.0
  (from 1.0.1), with `index_channel: operators` and `CHARTS_PUBLISH_TOKEN`. 2.0.0 runs the release
  preflight, the token check and the index's content gate before anything is pushed. It also does
  the pull-back and the index publish this repository did in its own `release-preflight`,
  `collect` and `publish-index` jobs, which are removed. `preflight` keeps the checks only this
  repository makes: lint passed on the tagged commit, both charts take `version` and `appVersion`
  from the tag, and the pin is not retracted as read at release time.
- A manual run defaults to a dry run (build and check everything, push nothing).
- Prompted by oasgen-provider 0.91.0, whose release did not start: its caller tracked the shared
  workflow at `@main`, and 2.0.0 made `index_channel` required. This repository was unaffected,
  because it pins by commit SHA.

## 2026-11-23 — oasgen-provider 0.90.0 (an Accept header on every request; a stuck-create known issue)

- Pinned oasgen-provider 0.90.0, from 0.87.0 in one step. 0.88.0 and 0.89.0 were measured
  (0.89.0 in full) but not released as pins: they only change RestDefinition validation this chart
  does not use. The upgrade regenerated all 25 RestDefinitions (`0.90.0-7b97a0b3…`) with no
  reconciler error, and a carried `GitRepository` kept its id. Live suites: 12/12, 194 checks. 756
  `Ready` conditions sampled, all with a reason.
- Every request now sends `Accept: application/json` (all 108 of this chart's operations, by count
  of its OpenAPI documents).
- **Known issue documented (oasgen-provider#901):** a create interrupted at the network level on a
  kind with a `findby` leaves the CR at `CreateOutcomeUnknown` for good, and its delete waits. Seen
  on 0.89.0, then captured on 0.90.0 with one controller pod and no restart: a retry of a refused
  create got `connection reset by peer`. The code involved dates from at least 0.70.0, so every
  release of this chart since 0.12.0 has it. Measured remedy: removing
  `krateo.io/external-create-pending` (12 s to `Ready=True` on a CR constructed in that state;
  about 1 s release for a stuck CR being deleted). Graceful controller restarts timed to an
  in-flight create (4 trials) did not reproduce it: each in-flight attempt finished before the pod
  stopped.
- Unchanged and re-measured:
  - `ExistenceAnswerable=False` on exactly the six kinds.
  - A stranded `GitPush` deletes in 0 s.
  - Duplicate `findby` matches are refused.
  - Both replicas stay Ready.
  - A lost create response on `Run`: 4 trials lost the response, 0 re-sent, 4 of 4 cleared by
    writing `status.id`.
  - `vendorResponse` carries Azure DevOps's refusal body in the controller log (captured live).

## 2026-11-22 — oasgen-provider 0.87.0 (a persistently refused create is reported)

- Pinned oasgen-provider 0.87.0, from 0.86.0 in one step. The upgrade regenerated all 25
  RestDefinitions (`0.87.0-438e422b…`) with no reconciler error, and a carried `GitRepository` kept
  its id. Live suites: 12/12, 194 checks. smoke-graph's membership-adoption check failed once on a
  single, unpolled read (the CR was Ready in 8 s and the next step found the membership). The check
  now polls like the rest, and smoke-graph alone passed 13/13. 757 `Ready` conditions sampled, all
  with a reason.
- `CreateRefusedPersistently` reached a live cluster for the first time. A `GitRepository` refused
  with 400 read `Ready=False/CreateRefusedPersistently` "(last status 400)" at 188 minutes, with its
  original `lastTransitionTime` and one `Ready` condition. On 0.85.2 and 0.86.0 it never appeared.
- Unchanged and re-measured:
  - `ExistenceAnswerable=False` on exactly the six kinds. Under 0.87.0's spec rule (#880) none of
    them has a spec field with its id's name.
  - A stranded `GitPush` deletes in 0 s.
  - Duplicate `findby` matches are refused.
  - Both replicas stay Ready.
  - A lost create response on `Run`: 4 trials lost the response, 0 re-sent, 4 of 4 cleared by
    writing `status.id`.

## 2026-11-22 — oasgen-provider 0.86.0 (a stranded CR can be deleted)

- Pinned oasgen-provider 0.86.0, from 0.84.0 in one step. The upgrade regenerated all 25
  RestDefinitions (`0.86.0-867547f5…`) with no reconciler error, and a carried `GitRepository` kept
  its id. Live suites: 12/12, 194 checks. Arms: no restart on a Secret-name change, and all 25
  controllers rolled on an `rdc.env` change, both ways. 779 `Ready` conditions sampled, all with a
  reason. The upgrade from 0.84.0 to 0.85.2 was measured the same way and also passed (194/194);
  0.85.2 was not pinned, because 0.86.0 followed within hours.
- Measured new behaviour, each predicted before the run:
  - a `GitPush` stranded by a 409 is released by a plain `kubectl delete` in 1 s (on 0.84.0 the same
    delete waited 300 s, until `krateo.io/deletion-policy=orphan` was set);
  - `ExistenceAnswerable=False` on exactly the six status-addressed kinds;
  - with two replicas per controller, both stay `Ready`.
- Still refused: two same-named groups on one page (#789). A lost create response on `Run`: 5
  trials lost the response, 0 re-sent, 5 of 5 cleared by writing `status.id`.
- `CreateRefusedPersistently` (from 0.85.0) never appeared on a live cluster, on 0.85.2 or 0.86.0.
  The runtime rewrites `Ready` after a failed create, so the controller's condition does not survive;
  upstream's fix is #877, not released. The condition's timestamp anchor did hold (unchanged for
  more than three hours).
- Harness: its scripts were swept from the session scratchpad mid-run for the third time. The
  harness now lives in durable storage.

## 2026-11-21 — oasgen-provider 0.84.0 (findby refuses duplicate matches)

- Pinned oasgen-provider 0.84.0, from 0.76.0 in one step. The upgrade regenerated all 25
  RestDefinitions (`0.84.0-de67f828…`) with no reconciler error, and a carried `GitRepository` kept
  its id. Live suites: 12/12, 183 checks. Arms: no restart on a Secret-name change, and all 25
  controllers rolled on an `rdc.env` change, both ways. 1293 `Ready` conditions sampled, all with a
  reason.
- The reason to upgrade: up to 0.82.0, `findby` adopts the first of several matching objects
  (oasgen-provider#789). Measured on `Group` without a scope: on 0.76.0 the CR adopted one of two
  same-named groups and its delete removed that group (two runs, a different group each time); on
  0.84.0 it refused and nothing was deleted. Two matches on different pages (#790) remain
  unrefused; that case could not be built here.
- Lost create response on `Run`, 0.84.0: 6 trials with the response lost, 0 re-sent, and 6 of 6
  stuck CRs cleared by writing `status.id`.
- 0.85.0 and 0.85.1 are skipped. 0.85.0 rendered no controller (measured here, upgrade from 0.76.0).
  0.85.1's controller template is refused by the API server (`livenessProbe: {}`, server-side dry
  run). Both are retracted upstream. `rdc.metrics.port` must stay unset on 0.81.0 to 0.85.1.
- New finding: on 0.84.0 a `GitPush` create refused with 409 stays at `CreateOutcomeUnknown`. The
  six kinds whose `get` needs a status id cannot leave that state by themselves. Upstream will stop
  setting the pending marker on such kinds; until then usage.md gives the remedy per case.
- Harness lessons: stopping a run mid-suite left fixed-name fixtures that the next run adopted, which
  voided one suite (rerun clean, 23/23). The pre-run sweep now covers fixed-name objects, and a
  run is stopped by its whole process tree. Release checks now include a server-side dry run of
  the controller template, not only a parse, which is what would have caught 0.85.1.

## 2026-11-17 — which `UnmodelledKeysWouldBeRemoved` warnings are real

- Measured against Azure DevOps on four kinds (`PolicyStatus`, `PolicyBuildValidation`,
  `PolicyRequiredReviewers`, `CheckApproval`). Of 9 warned keys, 6 were kept by an update that left
  them out and 3 were reset to their defaults: `manualQueueOnly`, `minimumApproverCount` and
  `blockedApprovers`. Every key Azure DevOps fills in itself (`type.*`, `resource.name`) was kept.
  usage.md now lists which warnings to act on.
- A second run measured `Pipeline`, `PipelinePermission` and `ServiceEndpointServicePrincipal`.
  `repository.checkoutSubmodules` and `repository.clean` were reset. `repository.name`,
  `repository.url` and `allPipelines.authorizedBy` / `authorizedOn` were kept; the last was not
  re-stamped by the update. `data.identityType` was not removed, but Azure DevOps assigns it, so a
  reset to its default could not be seen. The classification rules for those two rows were written
  down before the results were read. Totals across seven kinds: 16 key rows, 10 kept, 5 reset, 1
  not removed. The three other Check kinds are still unmeasured.
- Method: each key was set to a non-default value before the update, and the same update changed a
  field the CR does set, to show it applied. Two earlier attempts had harness bugs and are not used:
  one sent the check update with PUT instead of the chart's PATCH, and one used an approver setup
  Azure DevOps rejects (`minimumApproverCount` needs a single group reviewer, TF402457). The first of
  them left two test policies behind. They were deleted, and 0 remain.
- Chart 0.12.0 was released on oasgen-provider 0.76.0. The release-time retracted-version check ran
  for the first time on it and passed.

## 2026-11-17 — oasgen-provider 0.76.0 (a lost create response no longer duplicates)

- Pin moved from 0.73.0 straight to 0.76.0, skipping 0.74.0 and 0.75.0. It was measured on a
  disposable GKE cluster upgrading in place across both in one step, which is the path users of
  chart 0.11.0 take. All 25 RestDefinitions regenerated with the expected stamp
  (`0.76.0-74dbdeba…`), with no reconciler errors. A `GitRepository` created on 0.73.0 kept its id.
  - Live suites: 194/194 checks. 11 of 12 suites passed in run 076. Its smoke-perms results are
    void because the harness lost a helper script mid-suite; the suite was rerun alone on a fresh
    cluster with the same upgrade and passed 17/17.
  - The Ready census found nothing assumed up to date and nothing `NoIdentifierRecorded` outside the
    probe (455 conditions). A Secret-name change restarted no controller; an `rdc.env` add and remove
    rolled all 25 each time. `TeamProject`s deleted 0 to 30 s after creation were all deleted.
  - The forced race fired 5 of 5 with 0 duplicates, 35 of 35 across 0.71.0 to 0.76.0.
- The lost-response arm, unchanged across three releases, shows the fix landing:
  - on 0.74.0, 3 of 4 triggered trials re-sent the create;
  - on 0.75.0, 2 of 2 did (its fix did not reach these controllers);
  - on 0.76.0, the one triggered trial created once and stopped at `CreateOutcomeUnknown`.

  Writing the run's id into `status.id` cleared that CR in about 3 minutes with no new create, which
  was checked against the vendor's run ids. That arm's own verdict line first said otherwise because
  of a counting bug in the harness, since fixed.
- `UnmodelledKeysWouldBeRemoved` (from 0.74.0) raised the same 20 warnings on 10 kinds on 0.74.0 and
  0.76.0, now with full key lists. Upstream has since noted that the warning cannot tell whether an
  endpoint deletes an omitted key, so the docs present it as a prompt to check.
- Skip 0.77.0: oasgen-provider#758 leaves a findby kind whose create did not land reporting
  `Creating` indefinitely. This is upstream's reading, not measured here.
- The harness lost scripts from its working directory a second time (cause still unknown). The suite
  runner now checks each suite's scripts before and after it runs, and marks a suite void if one
  vanished, instead of reporting its failures.

## 2026-11-16 — a lost create response duplicates `Run` (measured); 0.74.0 and 0.75.0 not pinned

- oasgen-provider 0.74.0 passed the full regression here: 194/194 checks, 12 of 12 suites, both
  config arms clean, and the forced race at 0 duplicates (30 of 30 across 0.71.0 to 0.74.0). It was
  not pinned, because 0.75.0 followed the same day.
- A new arm makes a create's response get lost on purpose. It sets the controller's request timeout
  (0.74.0's `REST_CONTROLLER_REQUEST_TIMEOUT`) to the median POST latency measured from inside the
  cluster, then counts runs at Azure DevOps.
  - On 0.74.0, 3 of 4 trials where a POST timed out left 2 or 3 runs for one CR.
  - On 0.75.0, 2 of 2 did, so 0.75.0's fix does not reach these controllers (oasgen-provider#746).
  - The CR tracked only the last run each time. Default-timeout controls left one run.
  - Documented as a known issue for the current release, whose 0.73.0 has the same create path.
    The pin moves when 0.76.0 (#747) is released and measured with the same arm.
- The first design of that arm required a timeout above every GET and below every POST. The vendor's
  latency ranges overlap, so the first run voided before any trial (no data). The bound was stricter
  than needed: a timed-out read cannot cause a create.
- The controller's request counter undercounted where a pod had been replaced: its series carries
  the Deployment name as `service.instance.id`, so a new pod's count overwrote the old one. Runs
  counted at the vendor were the measurement throughout. Reported upstream.

## 2026-11-16 — oasgen-provider 0.73.0

- Pin moved from 0.72.0 to 0.73.0, measured on a disposable GKE cluster upgrading in place from
  0.72.0 with chart 0.10.0. The run waited for all five release artifacts before starting. They
  appeared about 40 minutes after the tag; a check 24 minutes in found none. All 25 RestDefinitions
  regenerated with the expected stamp (`0.73.0-f5f438c5…`), with no reconciler errors. A
  `GitRepository` created on 0.72.0 kept its id.
  - Live suites: 194/194 checks, 12 of 12 suites counted. The five suites that walk a paginated
    `findby` passed, but against this org every walk ends on page 1, so they show no regression in
    0.73.0's rebuilt walk (#710), not that multi-page walks work.
  - The Ready census counts 0.73.0's new `AssumedUpToDate` reason as well as the old message: 452
    sampled conditions, none assumed in either form, none `NoIdentifierRecorded` outside the probe.
    core-provider is not installed on these clusters, so nothing rolled the reason up.
  - A Secret-name change restarted no controller; an `rdc.env` add and remove rolled all 25
    controllers each time. `TeamProject`s deleted 0, 5, 15 and 30 s after creation were all deleted,
    on 0.72.0 and 0.73.0.
- A paging run measured the rebuilt walk on a multi-page `continuationToken` list for the first
  time: `TeamProject` with a test-only `$top=1` (6 projects, page order read twice and stable).
  Adopting the project on page 1 cost exactly 1 list request, and on page 2 exactly 2, counted on
  the controller's request metric for the list path only. So no over-paging after a match, and
  `$top` survived onto page 2. A first attempt produced no data (a harness bug in a count
  comparison) and was rerun.
- The forced race fired in 5 of 5 trials and duplicated in none; 25 of 25 across 0.71.0 to 0.73.0.
  One trial reached the stuck state by itself (its create-succeeded annotation write lost, logged as
  "cannot update managed resource annotations"). Writing its id into `status.id` cleared it with no
  new create, as it did for the three refused CRs and one CR made stuck by hand; the control held.

## 2026-11-16 — oasgen-provider 0.72.0 (remedy for a CR left without an id, measured)

- Pin moved from 0.71.0 to 0.72.0, measured on a disposable GKE cluster upgrading in place from
  0.71.0 with chart 0.9.0. As far as we know this was the first cluster run of 0.72.0 anywhere. All
  25 RestDefinitions regenerated with the expected stamp (`0.72.0-c26413da…`), with no reconciler
  errors and no provider restarts. A `GitRepository` created on 0.71.0 kept its id.
  - Live suites: 194/194 checks, 12 of 12 suites counted.
  - The status-field census filled every declared field on all 25 kinds. The Ready census found no
    CR "assumed up to date" and none `NoIdentifierRecorded` outside the probe (463 sampled Ready
    conditions, all with a reason).
  - `TeamProject`s deleted 0, 5 and 15 s after creation were all deleted, on 0.71.0 and 0.72.0. The
    30 s trial on 0.72.0 does not count: its id was already recorded when the delete was issued.
- The forced race on 0.72.0 fired in 5 of 5 trials and duplicated in none, and all 5 ended
  `NoIdentifierRecorded`. With 0.71.0 that is 20 of 20, 0 duplicates.
- **The remedy for a CR left without an id is now measured**, not only oasgen-provider's reading of
  the source. Writing the vendor id into `status.id` brought 3 refused CRs and 1 CR put into the
  stuck state by hand (by removing only its create-succeeded annotation) to `Ready=True` within one
  poll. The id stayed the same, Azure DevOps still held one policy per CR, and no create followed.
  For the stuck CR the runtime set the create-succeeded annotation again itself. A control CR left
  untouched stayed `NoIdentifierRecorded`.
- **Three harness scripts disappeared from the run's working directory mid-run** (cause unknown).
  Because of that, the `rdc.env` arm printed nothing instead of failing, and the closing digest
  check could not run. The scripts were rebuilt from the session history, the runner now refuses to
  start if a script it calls is missing (tested), and both arms ran again on a second cluster
  upgrading 0.71.0 to 0.72.0. A Secret-name change restarted no controller, and an `rdc.env` add
  and remove rolled all 25 controllers each time.
- `excludedSpecFields` can be edited from 0.72.0 (oasgen-provider#666). Rendered on 0.72.0, 84 of
  this chart's 86 entries change the CRD when removed. The other two, PullRequest's bracket-escaped
  branch filters, change nothing, because the findby binding already keeps them out of the spec. A
  positive control showed that plain entries do silence the "supplied by a fieldMapping" notice,
  and the bracket form does not (filed upstream as oasgen-provider#706). They stay, with their
  comment corrected.
- On 0.72.0, `status.schemaWarnings` already lists routine notices on 23 of 25 RestDefinitions, so
  an alert must match a specific message rather than a non-empty list.

## 2026-11-15 — oasgen-provider 0.71.0 (0.69.0 and 0.70.0 retracted)

- Upstream retracted 0.69.0, which chart 0.8.0 pinned, and 0.70.0, both in favour of 0.71.0, for
  the concurrent-write duplicate this chart measured (oasgen-provider#692). The `retracted-pin` job
  refused the 0.69.0 pin on `main` until this change.
- The forced-race probe on 0.70.0 (before the retraction): the race fired in 3 of 5 `PolicyStatus`
  trials, and all 3 duplicated. The 2 trials where it did not fire stayed clean, which is the
  control. Upstream traced that route to #347's retry branch and fixed it in 0.71.0 (#697).
- Pin moved from 0.69.0 to 0.71.0 (0.70.0 skipped), measured on a disposable GKE cluster upgrading
  in place from 0.69.0 with chart 0.8.0. All 25 RestDefinitions regenerated with the expected stamp
  (`0.71.0-0fb3cbe1…`), with no reconciler errors and no provider restarts. A `GitRepository`
  created on 0.69.0 kept its id.
  - Live suites: 194/194 checks, 12 of 12 suites counted.
  - A Secret-name change restarted no controller; an `rdc.env` add and remove rolled all 25
    controllers each time.
  - `TeamProject`s deleted 0, 5, 15 and 30 s after creation were all deleted, on 0.69.0 and 0.71.0.
  - The status-field census filled every declared field on all 25 kinds. The Ready census found no
    CR "assumed up to date" and none `NoIdentifierRecorded` outside the probe (479 sampled Ready
    conditions, all with a reason).
- The forced race on 0.71.0, in two runs (a probe-only run, then the probe inside the full
  regression): it fired in 15 of 15 trials (one Warning event each) and duplicated in none. Azure
  DevOps held exactly one policy per CR. 14 CRs ended `Ready=False`/`NoIdentifierRecorded`. One
  ended at a bare `Ready=False`/`Creating` with the cause only in `Synced` ("cannot determine
  creation result"): its annotation write had lost a race too. Reported upstream as
  unstructured-runtime#93, now decided as a distinct `Ready` reason (`CreateOutcomeUnknown`) that
  no oasgen-provider release carries yet. Both states need a human, and usage documents them as a
  known issue.
- The full regression on 0.70.0 was invalidated: it ran concurrently with the 0.70.0 probe run, and
  the two collided on fixed fixture names (10 failures in one suite). It was stopped between suites
  and its cluster torn down; 0.70.0 was retracted before it could be rerun. Runs whose suites
  overlap now run one at a time.
- 0.72.0 is published (excludedSpecFields becomes mutable, oasgen-provider#666) and not yet
  measured here. It is next.

## 2026-11-15 — oasgen-provider 0.69.0 (0.66.0 retracted)

- Upstream retracted 0.66.0, which chart 0.7.0 pinned (oasgen-provider#674). The defect needs a
  kind without a `create` verb, and all 25 kinds here declare one, so the chart was not affected.
  The 0.7.0 release notes now say it is superseded.
- CI gained a `retracted-pin` job, `hack/check-retracted.py`. It reads oasgen-provider's
  `retracted-versions.yaml` and refuses a pinned version on that list. An unreadable list fails
  closed (rc 2). Two controls run first: 0.66.0 must be refused with exactly rc 1, and 0.67.0 must
  pass.
- Pin moved from 0.66.0 straight to 0.69.0 (0.68.0 was measured but not pinned), measured on a
  disposable GKE cluster upgrading in place from 0.66.0 with chart 0.7.0. All 25 RestDefinitions
  regenerated with the expected stamp (`0.69.0-31069d35…`), with no reconciler errors and no
  provider restarts. A `GitRepository` created on 0.66.0 kept its id.
  - Live suites: 194/194 checks, 12 of 12 suites counted.
  - A Secret-name change restarted no controller; an `rdc.env` add and remove rolled all 25
    controllers each time.
  - `TeamProject`s deleted 0, 5, 15 and 30 s after creation were all deleted, on 0.66.0 and 0.69.0.
  - The status-field census filled every declared field on all 25 kinds.
  - A new Ready census found no CR "assumed up to date" and none `NoIdentifierRecorded`, on any run
    from 0.65.0 to 0.69.0. Every sampled Ready condition carried a reason, which is its control.
- A new probe measured duplicate risk (oasgen-provider#676) by sending an identical create twice and
  counting objects, with `Run` as the positive control. Azure DevOps accepts a duplicate
  `PolicyStatus`, `CheckTask` and `Run`, and refuses one for `GitRepository` and
  `ServiceEndpointToken` (409 on the name).
- The same probe then forced the trigger: a second field manager wrote the CR during its create, so
  the status write lost. On 0.69.0 this duplicated in 5 of 5 `PolicyStatus` trials (2 or 3 policies
  per CR, the extras orphaned on delete). The trigger was proven by 6 Warning events and 6 log lines.
  #687's refusal never appeared. Reported upstream and documented as a known issue. The first attempt
  of this probe, on 0.68.0, was void: its `PolicyStatus` spec lacked a required field, so the CRs
  never reached the controller.

## 2026-11-14 — oasgen-provider 0.66.0

- Pin moved from 0.65.0 to 0.66.0, measured on a disposable GKE cluster upgrading in place from
  0.65.0 with chart 0.6.0. All 25 RestDefinitions regenerated with the expected stamp
  (`0.66.0-a3e62546…`), with no reconciler errors and no provider restarts. A `GitRepository`
  created on 0.65.0 kept its id. All 25 kinds still declare both a create and a get.
- The 12 live suites ran 194 checks, and all 194 passed in one run. The run now also asserts how
  many suites ran (12 of 12), so a suite can no longer be dropped silently.
- A Secret-name change restarted no controller. Adding and then removing an `rdc.env` key rolled
  all 25 controllers each time. `TeamProject`s deleted 0, 5, 15 and 30 s after creation were all
  deleted at the vendor, before and after the upgrade. The status-field census filled every
  declared field on all 25 kinds over 163 minutes.
- oasgen-provider#668 is fixed in 0.66.0, measured. On 0.65.0, `ResolverDigestRecorded` vanished
  after a CR's first update. On 0.66.0, a dedicated test captured every write during a Secret
  rotation: the condition stayed `True` in all of them, including the one that set
  `Ready=False`/`Updating`. The test also repeated 0.65.0's results:
  - from a pre-0.65.0 CRD: `DigestFieldAbsent` and no update;
  - after regeneration: a rotation sends exactly one update, accepted by Azure DevOps, then none.
- `Ready` returned 3 minutes after the rotation's update (oasgen-provider#648, unchanged).

## 2026-11-14 — oasgen-provider 0.65.0

- Pin moved from 0.64.0 to 0.65.0, measured on disposable GKE clusters upgrading in place from
  0.64.0 with chart 0.5.0. All 25 RestDefinitions regenerated with the expected stamp
  (`0.65.0-c6c27537…`), with no reconciler errors and no provider restarts. A `GitRepository`
  created on 0.64.0 kept its id. All 25 kinds still declare both a create and a get.
- The 12 live suites ran 194 checks, and all 194 passed. Eleven suites ran in one run. The
  `TeamProject` adoption suite was left out of it by mistake, so it ran on its own after the same
  upgrade. It is now in the default suite list.
- A Secret-name change restarted no controller. Adding and then removing an `rdc.env` key rolled
  all 25 controllers each time. `TeamProject`s deleted 0, 5, 15 and 30 s after creation were all
  deleted at the vendor, before and after the upgrade. The status-field census filled every
  declared field on all 25 kinds over 157 minutes.
- New in 0.65.0: a rotated Secret value reaches Azure DevOps (oasgen-provider#598). Exactly the four
  `ServiceEndpoint*` CRDs gained `status.resolvedResolversDigest`; the other 21 kinds reference no
  Secret. This was predicted before the run. A dedicated test on a `ServiceEndpointToken` measured
  outgoing calls with the controller's own request counter:
  - recording the first digest sent no update;
  - a rotation sent exactly one update, which Azure DevOps accepted, then none;
  - with regeneration off, the old CRD reported `DigestFieldAbsent`, sent no update even after a
    rotation, and the CR was written exactly once.
  Azure DevOps never returns secret values, so the stored value itself cannot be read back.
- oasgen-provider#663 (a `secretRef` inside an object the vendor echoes) does not affect this
  chart: the four kinds converged after an update on 0.64.0 and 0.65.0, because the resolved secret
  lands in the same object.

## 2026-11-14 — oasgen-provider 0.64.0

- Pin moved from 0.63.1 to 0.64.0, measured on a disposable GKE cluster upgrading in place from
  0.63.1 with chart 0.4.0. All 25 RestDefinitions regenerated with the expected stamp
  (`0.64.0-17803279…`), with no reconciler errors and no provider restarts. A `GitRepository`
  created on 0.63.1 kept its id.
- All 25 kinds declare both a create and a get on the live RestDefinitions, so 0.64.0's new
  handling of kinds that cannot create does not reach this chart. This chart never sets
  `resources.limits.memory`, which the render chart now rejects.
- The 12 live suites ran 194 checks: 193 passed. One Group check failed when `kubectl wait` exited
  with an error after 99 s of its 420 s budget, while the Group was legitimately waiting for its
  controller's next poll. The suites discarded the error output, so the cause is not known. The
  suites now poll instead of using `kubectl wait`, keep the output of a failed check, and print the
  object's conditions and events on a timeout. The Group suite then passed all 13 checks on a fresh
  0.64.0 cluster.
- A Secret-name change restarted no controller. Adding and then removing an `rdc.env` key rolled
  every controller once each time. `TeamProject`s deleted 0, 5, 15 and 30 s after creation were all
  deleted at the vendor, before and after the upgrade.
- A status-field census sampled every CR for 154 minutes: every declared status field was filled on
  at least one CR of each of the 24 kinds observed (`Environment`'s CRs lived 13 s, too short to
  sample). So Azure DevOps sends every field this chart declares (relevant to
  oasgen-provider#642).
- `Ready` lags a successful create or update by up to one 3-minute poll (oasgen-provider#648); the
  census shows it on every kind.
- `VariableGroup`'s design was measured on Azure DevOps, using a self-hosted pipeline agent to read
  the secret values. A secret's value is never returned. An update that sends it as `null` or omits
  the value keeps the stored value, and a variable left out of the map is deleted. Filed as
  oasgen-provider#647 (a whole-map `secretRef` resolver).

## 2026-11-13 — oasgen-provider 0.63.1

- Pin moved from 0.62.0 to 0.63.1, measured on a disposable GKE cluster upgrading in place from
  0.62.0 with chart 0.3.0. All 25 RestDefinitions regenerated with the expected stamp
  (`0.63.1-692a993e…`), with no reconciler errors and no provider restarts. A `GitRepository`
  created on 0.62.0 kept its id.
- 0.63.1 passed all 12 live suites (194 checks), counting the new `TeamProject` adoption test and
  a separate re-run of the policy suite. A Secret-name change restarted no controller. Adding and
  then removing an `rdc.env` key rolled every controller once each time. `TeamProject`s deleted 0,
  5, 15 and 30 s after creation were all deleted at the vendor, before and after the upgrade.
- The first run's policy suite failed 5 checks because a local file holding a fixture id had
  disappeared. The suite now looks the fixture up in Azure DevOps by name.
- The stale-CRD bug fixed in 0.63.1 was reproduced on purpose on 0.62.0 and checked on 0.63.1
  ([usage](usage.md)). The `status.oasHash` repair was run for the first time. An upgrade turned
  out to clear a stale CRD, which corrects the 0.3.0 release notes.

## 2026-11-13 — TeamProject finds projects that are still being created

- `TeamProject`'s findby now sends `stateFilter=all`. Azure DevOps' project list defaults to
  `wellFormed`, which hides a new project (state `new`) for about 3–7 s. A CR deleted in that
  window could not find the project it had just created, so the project was orphaned
  (oasgen-provider#593 announces it on 0.62.0 but cannot avoid it).
- Measured on the vendor by polling the REST API: `all` lists a new project from the first second
  and does not list soft-deleted projects, which only `stateFilter=deleted` returns. So findby
  cannot adopt a project from the recycle bin.
- Measured on 0.62.0 with this as the only change: TeamProjects deleted 0, 5, 15 and 30 s after
  their create were all deleted at the vendor, with no orphan and no warning. With the default
  filter, the 0 s trial had been orphaned.

## 2026-11-13 — oasgen-provider 0.62.0

- Pin moved from 0.61.0 to 0.62.0, measured on a disposable GKE cluster upgrading in place from
  0.61.0. All 25 RestDefinitions regenerated with the expected stamp (`0.62.0-8d6143fc…`), with
  no reconciler errors and no provider restarts. A `GitRepository` created on 0.61.0 kept its id.
  The run passed 178 of 178 checks across 11 live suites. A Secret-name change restarted no
  controller (#588). Adding and then removing an `rdc.env` key rolled every controller once each
  time (#599).
- oasgen-provider#593, a CR deleted inside its create window: one `TeamProject` per trial was
  deleted 0, 5, 15 and 30 s after its create was sent, before `status.id` was set. On 0.61.0 all 4
  orphaned the project with no event. On 0.62.0 the 5, 15 and 30 s trials deleted the project. At
  0 s the project was still orphaned, but the CR now carried an `OrphanedExternalResourcePossible`
  Warning, because Azure DevOps' default project list hides a project for its first seconds.
- The first run was cut off midway when the session driving it exited. Runs now start detached.
  The next run removes what an interrupted suite left in Azure DevOps, matching only the exact
  per-run names.

## 2026-11-12 — oasgen-provider 0.61.0

- Pin moved from 0.57.0 to 0.61.0. It skips 0.59.0 (oasgen-provider#599) and 0.60.0, which was
  superseded by 0.61.0 on the morning its regression was due.
- Measured on a disposable GKE cluster, upgrading in place from 0.57.0, the path a user takes:
  CRDs chart, then the provider. All 25 RestDefinitions regenerated with the expected build
  stamp (`0.61.0-05546c0e…`, worked out before the run), no reconciler errors and no provider
  restarts. A `GitRepository` created on 0.57.0 stayed Ready with the same id, and its later
  delete removed it from Azure DevOps.
- Full regression on 0.61.0: 178 of 178 checks across 11 live suites. The adoption step now also
  asserts `Synced=True` on the adopted connection (oasgen-provider#540).
- Controller restarts: a change to the Secrets a kind references no longer restarts its controller
  (#588; Deployment revision unchanged over 240 s, longer than the provider's poll). Adding and
  then removing an `rdc.env` key changed all 25 controller ConfigMaps and rolled every controller
  exactly once each time (#599, #595).
- The PAT for these runs now comes from GCP Secret Manager through External Secrets Operator and
  Workload Identity, so a run needs no one at the keyboard.

## 2026-11-11 — Not moving to oasgen-provider 0.59.0

- The 0.57.0 entry below says #579 and #588 were planned for 0.59.0. 0.59.0 fixes #579, but its
  #588 change never restarts a generated controller when its ConfigMap changes
  (oasgen-provider#599), so an `rdc.env` change never reaches a running controller.
- Measured on a disposable GKE cluster: adding and then removing `REST_CONTROLLER_DEBUG` changed all
  25 controller ConfigMaps; the Deployment revision stayed at 1 and every pod was still the one
  created at install. A change to the Secrets a kind references alone correctly caused no restart.
- The pin stays at 0.57.0 until the release carrying #599 and #597 passes the same check.

## 2026-11-11 — GitPush and PullRequest take the repository GUID

- `spec.repositoryId` on `GitPush` and `PullRequest` must be the repository's GUID; the CRD refuses
  a name (pattern on the path parameter, carried into the generated CRD on 0.56.0 and 0.57.0).
- Why: the regression renamed a repository that two `GitPush` CRs named. Their next get answered
  404, they read as absent, and each re-sent its create (two `CannotCreateExternalResource` 404s).
  It failed only because nothing held the old name; a repository that did would have received
  the same commits again. A `PullRequest` would be opened in that other repository.
- Breaking for a CR written with a name: set `repositoryId` to `GitRepository` `status.id`.
  The example takes it from there (`REPO_ID`).

## 2026-11-11 — oasgen-provider 0.57.0

- Pin moved from 0.56.0 to 0.57.0. The cluster upgraded in place: CRDs chart first (its
  RestDefinition CRD is byte-identical to 0.56.0's), then the provider. All 25 RestDefinitions
  re-rendered and stamped `0.57.0-cb969ddcecee…`, every controller rolled to
  rest-dynamic-controller 0.57.0, and the live CRs kept identical conditions. The render check
  gives the same 53 warnings on 0.56.0 and 0.57.0.
- Full regression on 0.57.0: 171 of 173 checks across 11 live suites. Both failures were the
  tests, and both reran clean once fixed: a drift check that could pass before the drift reached
  Azure DevOps, and a create check whose wait could fail on a busy control plane.
- Adopting an existing service connection now converges (oasgen-provider#540): smoke-se 50/50.
- Logging: 0.57.0 redacts the error-body snippet and verbose response dumps (#566, #567).
- Found and reported upstream: one status-update conflict per RestDefinition on upgrade
  (oasgen-provider#579) and an unconditional controller restart whenever a kind's set of
  referenced Secrets changes (#588, measured: the ConfigMap and image unchanged, the pod restarted).
  Both are harmless here and planned for 0.59.0.
- Forward only: #544 and #545 make a 0.57.0-reconciled CR unsupported on 0.56.0.

## 2026-11-11 — 0.1.0

- First release: both charts at 0.1.0 in GHCR and the krateo-blueprints helm index (`operators`),
  25 kinds, pinned to oasgen-provider 0.56.0. The index copies are byte-identical to GHCR's.
- Usage now states what the controller logs unredacted on 0.56.0: the error-body snippet of every
  failed call at INFO (oasgen-provider#567) and, under `connector-verbose`, response bodies (#566).

## 2026-11-09 — oasgen-provider 0.56.0 and Phase 2c

- Pin moved from 0.55.0 to 0.56.0. The cluster upgraded in place (CRDs chart first, then the
  provider); `status.secretRefDigest` read back on every RestDefinition, so no new field was pruned.
  The render check gives the same 53 warnings on 0.55.0 and 0.56.0 across all 25 kinds.
- Full regression of the 21 previously shipped kinds on 0.56.0: 123 checks across 10 live suites, no
  failures.
- Four service-connection kinds, one per authorization scheme, live-verified on 0.56.0:
  `ServiceEndpointUsernamePassword`, `ServiceEndpointToken`, `ServiceEndpointGitHubToken` and
  `ServiceEndpointServicePrincipal`. The secret comes from a Kubernetes Secret through a `secretRef`
  resolver; 0.56.0 grants the controller read access to exactly the Secrets the CRs name
  (oasgen-provider#510, #527). Covered: create, no drift across a poll, update, delete, two CRs with two
  Secrets, a connection shared with two projects (deleted from both), and the grant revoked after
  the last CR goes (48 to 181 s, healthy CRs).
- Measured and recorded: schemes and parameter names come from `GET _apis/serviceendpoint/types`
  (there is no PersonalAccessToken scheme: a GitHub token is scheme `Token` with `AccessToken`; `npm`
  does not take `Token`). A `secretRef` mapping must name its source in `inCustomResource`, or the
  reference object is sent and Azure DevOps answers 400 (oasgen-provider#537). Dropping the redacted
  `null` secret from the response emptied `parameters` and read as drift, so no transform drops it.
- Not yet: adopting an existing connection finds it but never converges, because the update
  demands a per-resource Role that only a create makes (oasgen-provider#540, removal decided
  upstream; present since at least 0.52.0).

## 2026-11-09 — Phase 3

- Four more native kinds, live-verified on oasgen-provider 0.55.0: `Group` and `GroupMembership`
  (Graph, `vssps.dev.azure.com`), `RepositoryPermission` (Git security namespace) and
  `FeedPermission`.
- Permissions take user terms: ids, a Group's Graph descriptor and named permissions or a role. The
  security token and the identity descriptor are derived by request jq (measured: the identity
  descriptor is the base64-decoded `vssgp.` descriptor), and the jq refuses a missing or malformed
  component. Every permission defaults to `NotSet`, so a bit set outside the CR is corrected.
- Measured and recorded: group create returns the existing same-named group, update is JSON Patch
  `replace` only (an empty patch is a 500), delete leaves a readable tombstone; Graph reads are
  eventually consistent; a second feed-permission removal answers 500.
- Held: `User` (built, verified for valid principals): a failed add is HTTP 200 with
  `isSuccess: false`, which oasgen cannot surface yet (oasgen-provider#529, filed).
- `trim-oas`: an unkept HEAD operation no longer leaks into an asset, and a `move` patch op
  specialises templated path segments.

## 2026-11-08 — oasgen-provider 0.55.0

- Pin moved from 0.54.1 to 0.55.0 after a live check: the cluster upgraded in place (CRDs chart,
  then provider chart; every controller rolled, live CRs stayed Ready), then the full scripted
  suite passed 94/94 against Azure DevOps (every shipped kind: create, no drift, update, delete, and
  adoption with drift corrected for every findby kind).
- 0.55.0 fixes oasgen-provider#514: a bracket-escaped `inQuery` binding is recognised as supplying
  its parameter. `PullRequest` keeps the two escaped exclusions; they are now redundant but still
  correct, and `excludedSpecFields` is append-only once released.
- 0.55.0 adds an `AbsenceInferredFromUnmatchedListing` event (oasgen-provider#485): one `Normal`
  event on a findby kind's first create, `Warning` only when absence keeps being inferred for the
  same spec generation. Observed exactly once per create in the suite.

## 2026-11-08 — Phase 4 (Run)

- `Run`, live-verified on oasgen-provider 0.54.1: a CR triggers one run of a YAML pipeline and
  reports its state and result. Every POST starts a new run, so there is no adoption; a run is
  immutable; deleting the CR releases it and keeps the run, its logs and history.
- `SecureFile` is not shipped: its upload body is the raw file bytes (from a Secret), which a verb
  cannot send today (oasgen-provider#521, measured: Azure DevOps stores the request bytes verbatim,
  so a JSON body would silently become the file), and Secret-backed kinds wait on #510.

## 2026-11-08 — Phase 2b

- Five more native kinds, live-verified on oasgen-provider 0.54.1: `PullRequest` (delete abandons;
  an abandoned PR is absent), `PolicyBuildValidation`, `PolicyRequiredReviewers`, `PolicyStatus`
  (one typed kind per branch-policy type; soft delete via `isDeleted`), and `Feed` (Azure Artifacts,
  on `feeds.dev.azure.com`; soft delete, name stays reserved).
- Measured and recorded in the recipes: one active PR per branch pair, policy uniqueness per type
  (one-per-branch types 403 a second), false flags omitted from reads (normalised), unset policy
  settings returned null (dropped), the `validDuration`/`queueOnSourceUpdateOnly` rule.
- Held: the four one-per-branch policy kinds. Their lifecycle passes, but their identity sits in
  `settings.scope[0]` and index-path identifiers never match on 0.54.1 (oasgen-provider#517, #519);
  a pre-existing policy then wedges the CR on a 403 misread as authorisation (#518).
- Verified on the wire that bracket-escaped `inQuery` bindings are sent (oasgen-provider#514 is
  generation-only).

## 2026-11-07 — Phase 2a

- Seven more native kinds, live-verified on oasgen-provider 0.54.1: `TeamProject` (async
  create/update/delete via operations), `Environment`, `Queue` (pool by id), and one kind per check
  type: `CheckApproval`, `CheckExclusiveLock`, `CheckRequiredTemplate`, `CheckTask`.
- Recipes can `include` an operation from a second archived spec (the projects poll endpoint).
- Measured corrections, each recorded in its recipe: 202 + operation for project writes, 204 deletes,
  list envelopes, the plain list overloads where the archive kept the "by ids/names" ones, the
  missing check `settings` and `version`, lowercased check type ids.
- Held: `Team` (verified; waits on offset pagination, oasgen-provider#486) and the service-connection
  kinds (wait on oasgen-provider#510).
- Upstream issues filed: oasgen-provider #505, #506, #507, #508, #510; measurements posted on #486.

## 2026-11-07 — Publish to the helm index, not only GHCR

The organisation adopted one publishing standard (krateo-blueprints/charts `PUBLISHING.md`): a
chart in GHCR and missing from the helm index is not published, because the Marketplace installs
from the index.

- **Channel `operators`:** neither chart ships a CompositionDefinition.
- **Same bytes:** after the shared `release-oci` push, the release pulls both charts back from
  GHCR and hands those archives to the publisher.
- **Refuse before publishing:** plain-semver tag, a successful `lint.yaml` run on the tagged
  commit, and `CHARTS_PUBLISH_TOKEN` present, all checked before GHCR holds anything.
- **Names are free:** neither `azuredevops-provider-kog` nor `azuredevops-provider-kog-config`
  had an entry in either channel's index.

## 2026-11-07 — oasgen-provider 0.54.1

- Re-verified on 0.54.1 before moving the pin: the live cluster upgraded in place (all
  RestDefinitions re-rendered, every controller rolled, every live CR stayed Ready), then a fresh
  full lifecycle of the four Phase 1 kinds passed 21 of 21 checks.
- 0.54.1 persists `status.schemaWarnings` (oasgen-provider#492). None of the issues this
  repository filed is in it; the documented limits are unchanged.

## 2026-11-07 — Phase 1

- Four native kinds, live-verified against a real organisation: `GitRepository` (create, no
  drift, rename, adoption, soft delete, name reuse), `GitPush` (initial and follow-up pushes;
  repository `defaultBranch` set), `Pipeline` (create, no drift, rename via PUT+revision,
  adoption, delete), `PipelinePermission` (grant, spec revoke, drift-free via `defaultIfAbsent`).
- OpenAPI documents generated from Microsoft's spec archived in Software Heritage (the GitHub repo
  is gone) and converted to OpenAPI 3.0.3, because rest-dynamic-controller 0.54.0 cannot load
  Swagger 2.0 (oasgen-provider#499).
- Measured corrections to Microsoft's document: `{count, value}` list envelopes, push returns 201,
  create-body `project` dropped (the URL addresses it), narrowed request schemas for pushes and
  YAML pipelines.
- `PipelinePermission` ships without a delete verb: the permissions GET always returns 200, so
  a revoking delete held the finalizer forever (oasgen-provider#502).
- CI: assets regenerate from recipes; every RestDefinition renders through oasgen-render; query
  parameters cannot leak into specs; the config chart validates against generated CRDs. Each check
  was proven by mutation.
- Upstream issues filed: oasgen-provider #491, #496, #497, #498, #499, #502, #503.

## 2026-11-07 — Phase 0

- Repository scaffolded on the github-provider-kog layout.
- Decisions: oasgen-provider 0.54.0; group `azuredevops.krateo.io` (mutually exclusive with the
  classic provider); singular kind names; native `dependentLookups` for name→id resolution; a
  dedicated `GitPush` kind for repository initialisation; `Pipeline` on `build/definitions`;
  no plugin.
- Filed oasgen-provider #490 (a delete is sent without a lookup-supplied query parameter). It
  blocks the permission kinds' delete verb.
