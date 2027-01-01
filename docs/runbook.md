---
type: Runbook
title: azuredevops-provider-kog — operator runbook and alerts
description: What to watch and what to do when running azuredevops-provider-kog on oasgen-provider 1.8.3 (chart 0.26.0), 1.11.0 (chart 0.27.0), 1.16.0 (chart 0.28.0), 1.17.0 (chart 0.29.0), 1.18.0 (chart 0.30.0), 1.19.0 (chart 0.31.0), 1.20.0 (chart 0.32.0), 1.21.0 (chart 0.33.0), 1.22.0 (chart 0.34.0), 1.24.0 (chart 0.35.0), 1.24.2 (chart 0.36.0), 1.26.1 (chart 0.39.0) or 1.26.2 (chart 0.39.1) — alert thresholds derived from a 61.8 h soak baseline measured on 1.8.3, and a step for every Ready reason the controllers can write.
resource: oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog
tags: [runbook, alerts, operations, ready-reasons, soak]
timestamp: 2026-12-09T00:00:00Z
---

# Operator runbook and alerts

This page is for the person who runs the provider. It covers chart **0.26.0** on oasgen-provider
**1.8.3**, chart **0.27.0** on oasgen-provider **1.11.0** and chart **0.28.0** on oasgen-provider
**1.16.0**, chart **0.29.0** on oasgen-provider **1.17.0** and chart **0.30.0** on oasgen-provider **1.18.0** and chart **0.31.0** on oasgen-provider **1.19.0** and chart **0.32.0** on oasgen-provider **1.20.0** and chart **0.33.0** on oasgen-provider **1.21.0** and chart **0.34.0** on oasgen-provider **1.22.0** and chart **0.35.0** on oasgen-provider **1.24.0** and chart **0.36.0** on oasgen-provider **1.24.2** and chart **0.39.0** on oasgen-provider **1.26.1** and chart **0.39.1** on oasgen-provider **1.26.2**: the alerts to set up, the number behind
each threshold, and what to do for every `Ready` reason the generated controllers can write.

**Which version each statement is about.** Every measured number on this page (the soak, the alert
thresholds A1 to A9, the per-reason timings) was measured on **1.8.3**. The 1.11.0 statements come
from two places. One is the live regression of 1.8.3 to 1.11.0 on a kind cluster (Kubernetes 1.36,
2026-12-17), a functional regression and not a soak. The other is the oasgen-provider source at tag
1.11.0; statements read only from it are labelled "1.11.0 source" and were not run on a cluster. Where
a 1.8.3 statement was replaced or extended, both versions are given.
The parts that differ in 1.16.0 were read from the oasgen-provider source and `docs/log.md` at tag
1.16.0 (commit 73cee92) and are labelled "1.16.0 source": they were not run on a cluster.

**Upgrade order for 1.16.0 (measured).** Chart 0.28.0 fails at install on oasgen-provider 1.11.0, so
upgrade `oasgen-provider-crds` and `oasgen-provider` to 1.16.0 first, with chart 0.27.0 still installed,
and only then the chart and the config chart to 0.28.0. See
[usage](./usage.md#upgrading-oasgen-provider-to-1160).

**Upgrade to 1.17.0.** `oasgen-provider-crds`, then `oasgen-provider`, then chart 0.29.0; nothing else. See
[usage](./usage.md#upgrading-oasgen-provider-to-1170).

**Upgrade to 1.18.0.** `oasgen-provider-crds`, then `oasgen-provider`, then chart 0.30.0; nothing else. See
[usage](./usage.md#upgrading-oasgen-provider-to-1180).

**Upgrade to 1.19.0.** First look in `rdc.endpointAllowlist` for an entry that contains `@` and remove the credential: on
1.19.0 such an entry makes the controller refuse every write. Then `oasgen-provider-crds`, then `oasgen-provider`, then
chart 0.31.0. See [usage](./usage.md#upgrading-oasgen-provider-to-1190).

**Upgrade to 1.20.0.** `oasgen-provider-crds`, then `oasgen-provider`, then chart 0.32.0. Helm now refuses an
`rdc.endpointAllowlist` entry that contains `@`, so fix the entry first if helm names it, and rotate the credential: helm's
message shows it in clear ([oasgen-provider#1336](https://github.com/krateo-platformops/oasgen-provider/issues/1336)). Every generated controller rolls
once, because its pods get new labels. See [usage](./usage.md#upgrading-oasgen-provider-to-1200).

**Upgrade to 1.21.0.** Wait until no `TeamProject` has an update pending. Then `oasgen-provider-crds`, then
`oasgen-provider`, then chart 0.33.1, which needs 1.21.0 or later. To go back, install chart 0.32.0 before downgrading
`oasgen-provider`. Every generated controller restarts. See [usage](./usage.md#upgrading-oasgen-provider-to-1210).

**Upgrade to 1.22.0.** Do not change referenced Secrets while it runs. `oasgen-provider-crds`, then `oasgen-provider`,
then chart 0.34.0. Every generated controller restarts. To go back, read the steps first: an unprepared downgrade writes
every resource that references a Secret. See [usage](./usage.md#upgrading-oasgen-provider-to-1220).

**Upgrade to 1.24.0.** `oasgen-provider-crds`, then `oasgen-provider`, then chart 0.35.0. See
[usage](./usage.md#upgrading-oasgen-provider-to-1240).

**Upgrade to 1.24.2.** `oasgen-provider-crds`, then `oasgen-provider`, then chart 0.36.0. Never 1.24.1. See
[usage](./usage.md#upgrading-oasgen-provider-to-1242).

**Upgrade to 1.26.2.** `oasgen-provider-crds`, then `oasgen-provider`, then chart 0.39.1. Every generated controller
restarts once, and its pod may take up to 75 seconds to stop. See
[usage](./usage.md#upgrading-oasgen-provider-to-1262).

> **Runbook reviewed against the 1.11.0 runtime: source, plus a functional live regression.** The
> alert thresholds A1 to A9 are the 1.8.3 soak values and were **not re-derived** on 1.11.0: the live
> regression (kind cluster, Kubernetes 1.36, 2026-12-17; upgrade 1.8.3 to 1.11.0, all 25
> RestDefinitions regenerated; 12 live suites, 194 checks, 0 failures) was not a soak and took no
> timing baseline. It did exercise the 1.11.0 reason set. The `Ready` reasons read from the CRs in
> it were `Available`, `Creating`, `Updating`, `Deleting`, `Pending` and `ObserveFailed`
> (`Unknown`), and, in two purpose-built arms, `NoIdentifierRecorded` and
> `SpecChangeOutsideCompareScope`. Reasons that did not appear in that run keep their "1.11.0
> source" or "not measured" label below.

Every threshold below comes from one measurement, the 72 h soak, and says how it was derived. Where
nothing was measured the text says "not measured" and gives only what the upstream source states.

> **Checked against the 1.26.1 to 1.26.2 diff (source-read).** The only runtime change: a secret value is now also hidden
> in the logs when it appears there in an encoded form (JSON or URL escaping). Nothing on this page changes.
>
> **Checked against the 1.24.2 to 1.26.1 diff (source-read; nothing here was run).** What matters on this page:
>
> - The event and log line for a refused request (403, or the endpoint policy) now say that it is tried again on every
>   resync. Before they said it was not; the retry itself did not change.
> - Two new `Ready` reasons, `PaginationIncompleteAtMaxPages` and `PaginationPageUnreadable` (both `converging`). They
>   need `pagination` on a `get` verb, which this chart does not declare.
> - The messages for `CreateOutcomeUnknown`, `CreateOutcomeUnresolved` and `DeletionWaitsOnCreateOutcome`, and of an
>   unanswered create, now also name `krateo.io/deletion-policy: orphan` (unstructured-runtime 1.51.7).
> - The look that follows a create or update now goes ahead of the periodic ones, so `Ready` can come sooner.
> - oasgen-provider restores a controller that is not ready because its RBAC was deleted or its render is older. The
>   RestDefinition's `Unavailable` message says which.
> - A generated controller's pod may take up to 75 seconds to stop.
>
> Statements below are older and were not re-measured on 1.26.1.
>
> **Checked against the 1.24.0 to 1.24.2 diff (source-read).** The only runtime change is in oasgen-provider: the labels
> of a controller's key Secret are shortened past 63 characters. No `Ready` reason changes. Statements below are older and
> were not re-measured on 1.24.2.
>
> **Checked against the 1.22.0 to 1.24.0 diff (source-read).** Runtime changes: which RestDefinition a controller reads
> when several declare one kind, and the deletion of a RestDefinition that does not own the CRD (it completes and leaves
> the shared RBAC). New errors on a custom
> resource: `records RestDefinition <namespace>/<name> as its owner, and no RestDefinition of that name declares this
> kind`, and `records no owning RestDefinition and <n> RestDefinitions declare this kind (...); refusing to choose between
> them`. No existing `Ready` reason is changed. Statements below are older and were not re-measured on 1.24.0.
>
> **Checked against the 1.21.0 to 1.22.0 diff (source-read).** Runtime changes: the keyed resolver digest, with two new
> `ResolverDigestRecorded` reasons (below); `Ready=False`/`Creating` now carries the cause as its message on the one path
> where it was empty; audit records name a delegated RESTAction (this chart has none); the ownership Lease timings can be
> set (`REST_CONTROLLER_LEASE_*`, defaults unchanged). No existing `Ready` reason is changed. Statements below are older
> and were not re-measured on 1.22.0.
>
> **Checked against the 1.20.0 to 1.21.0 diff (source-read; nothing here was run).** The oasgen-provider compare
> 1.20.0...1.21.0 has 9 commits and 33 files. Runtime changes in the rest-dynamic-controller: a pending update no longer rewrites
> `status` (so `status.id` stays; `TeamProject` is the kind here that is async), `omitUnchanged` (used by `TeamProject`
> for `name`; it logs an `Info` line starting `omitUnchanged names a spec field` if a declaration cannot take effect), and
> audit records, where an endpoint-policy refusal is now denied instead of failed. No `Ready` reason, condition message,
> event or log line this runbook quotes is changed in that diff, and `ready-reasons.json` is not among the changed files.
> Statements below are 1.16.0 to 1.20.0 statements or older and were not re-measured on 1.21.0.
>
> **Checked against the 1.19.0 to 1.20.0 diff (source-read; nothing here was run).** The oasgen-provider compare
> 1.19.0...1.20.0 has 5 commits and 24 files. Runtime changes: the rest-dynamic-controller can classify a 409 answer to a create as
> "nothing was created" with a new opt-in predicate (`conflictNotCreatedBody`; this chart does not use it), and the `Info` line it
> logs for an unclassified 409 now names both fields. The `oasgen-provider` chart adds pod labels to generated controllers, and its
> values schema refuses an allowlist entry with `@`. No `Ready` reason, condition message or event this runbook quotes is in that
> diff, and `ready-reasons.json` is not among the changed files. Statements below are 1.16.0, 1.17.0, 1.18.0 or 1.19.0 statements and
> were not re-measured on 1.20.0.
>
> **Checked against the 1.18.0 to 1.19.0 diff (source-read; nothing here was run).** The oasgen-provider compare
> 1.18.0...1.19.0 has 4 commits and 7 files. The only change in its own runtime code is in the rest-dynamic-controller's host policy
> (`hostpolicy.go`): a server address or allowlist entry with userinfo is refused, and the userinfo is redacted
> in what the policy returns. The other files are a newer audit library (not read), CI and upstream documentation. No `Ready` reason,
> condition message, event or log line this runbook quotes is in that diff, and `ready-reasons.json` is not among the
> changed files. Statements below are 1.16.0, 1.17.0 or 1.18.0 statements and were not re-measured on 1.19.0.
>
> **Checked against the 1.17.0 to 1.18.0 diff (source-read; nothing here was run).** The oasgen-provider compare
> 1.17.0...1.18.0 has 3 commits and 7 files. The only runtime change is in the rest-dynamic-controller: the audit
> record's message for a write that failed at the network level (no HTTP status) no longer contains the request URL.
> No `Ready` reason, condition message, event or log line this runbook quotes is in that diff, and
> `ready-reasons.json` is not among the changed files. Statements below are 1.16.0 or 1.17.0 statements and were not
> re-measured on 1.18.0.
>
> **Checked against the 1.16.0 to 1.17.0 diff.** The oasgen-provider compare 1.16.0...1.17.0 has 21 files, none
> defining a reason or message this runbook quotes. Checked: `go/rest-dynamic-controller/docs/ready-reasons.json`
> (only the `_inheritedFrom.tag` line changed, v1.51.1 to v1.51.2; the reason lists are untouched),
> `docs/ready-reasons.md` (not in the diff), and `restResources.go` and `create_in_flight.go` (the guard that
> reports a declined create absent, issue 1302; no reason string added or changed). Statements below are
> 1.16.0 statements and were not re-measured on 1.17.0.
>
> **Runbook reviewed against the 1.16.0 runtime: source only.** 1.16.0 source: no row of the reason
> table this repo owns changed, four were added, and the alert definitions A1 to A9 do not depend on
> any of the changes, so the thresholds are carried unchanged. They have not been re-derived on 1.16.0.
> See "The reason set, 1.11.0 to 1.16.0" below.
>
> The live regression of 1.11.0 to 1.16.0 (disposable GKE cluster, Kubernetes 1.36, 2026-12-19) was functional, not a
> soak: 12 of 12 suites, 194 passed, 0 failed. Nothing it measured contradicts the 1.16.0-source statements below
> (the `Queue` pool-name failure is now measured, and the three create-only drift reports match 1.11.0). It did not
> re-derive A1 to A9, and it did not measure the 1.16.0-source reason additions, so those stay source-read. One
> measured operational finding is under "A controller can miss a rollout after an `rdc.env` change" below.

## What the numbers are based on

The thresholds A1 to A9 were measured on oasgen-provider 1.8.3. They are carried to 1.11.0 unchanged
and were not re-derived there: the 1.11.0 regression was functional, not a soak, so no 1.11.0
baseline exists.

| | |
|---|---|
| Run | one soak, oasgen-provider 1.8.3, chart 0.26.0 |
| Cluster | one 3-node GKE cluster (e2-standard-4, GKE 1.36.6), `resyncInterval` 180 s |
| Deployed | **19 of the chart's 25 kinds**, 28 CRs (the other 6 were not deployed: `CheckApproval`, `CheckRequiredTemplate`, `PullRequest`, `Queue`, `Run`, `ServiceEndpointServicePrincipal`) |
| Clean window | **61.8 h**: 2026-12-06T07:57:14Z to 2026-12-08T21:46:36Z, 748 fully-read samples, one every 300 s (longest gap 491 s) |
| Not used | the last 10.2 h of the planned 72 h: the cluster API became unreachable (the billing of the test project was disabled) and every read failed |
| Load | 10 of 11 planned controller rollouts, one node drain, 472 spec edits, one PAT re-sync, 2 of 3 drift injections |

Every per-hour figure is computed by `baselines.py` over those samples (hour *i* = *t0* + *i* h to
*t0* + *i*+1 h, 62 buckets, the last one 0.82 h long). The script (`baselines.py`, run with `python3 -I`) is in the soak harness, not in this repository; its full
output is in the description of the pull request that added this page. A threshold of the form "above the highest hour seen" cannot
fire on the baseline it came from, and says nothing about how quickly it catches a real fault.

**One cluster, one resync interval, one Azure DevOps project, 19 kinds.** A cluster with more CRs
produces proportionally more of the per-hour events below; scale those thresholds by CR count before
using them. The 12 s to 58 s spec-edit latencies (472 of 472 within 240 s, p50 14.7 s, p95 22.0 s)
scale with `resyncInterval`, not with the number of CRs.

## Which condition source is readable by what

- **Standard metrics (kube-state-metrics):** pod restarts, termination reasons, Deployment
  availability. The PromQL below uses only the standard series.
- **CR conditions (`Ready`, `Synced`):** no metric was measured, and this chart ships no
  kube-state-metrics custom-resource configuration. The controllers can expose a Prometheus listener
  (`rdc.metrics.port`, which oasgen-provider 1.8.3 renders, see
  [usage](./usage.md#upgrading-oasgen-provider-to-160)), but the soak ran with it unset, so no
  controller metric name or value was read and none is given here. Alert on conditions with the
  `kubectl` queries below, run from a CronJob or an external check, or with your own
  custom-resource-state configuration.
- **Warning events and controller logs:** not metric series either. Queries are given with `kubectl`;
  turn them into alerts with whatever event and log pipeline you run.

## Quick triage

CRs that are not `Ready=True`, with the reason and how long (seconds) the condition has held. Run it
per kind, or loop over the group. The queries were syntax-checked with `jq` against a hand-made
list; they were not run on a cluster.

```sh
for r in $(kubectl api-resources --api-group=azuredevops.krateo.io -o name | grep -v 'configurations$'); do
  kubectl get "$r" -A -o json
done | jq -r '.items[] | . as $o
  | ([.status.conditions[]? | select(.type=="Ready")][0]) as $r
  | select($r.status != "True")
  | [$o.kind, $o.metadata.namespace, $o.metadata.name, ($r.status // "none"), ($r.reason // "none"),
     (if $r.lastTransitionTime then ((now - ($r.lastTransitionTime|fromdateiso8601))|floor|tostring) else "none" end)]
  | @tsv'
```

A CR with no `Ready` condition prints `none`. **Do not read the age as "time since the first
failure" for `CreateRefusedPersistently`**: a single failed read gives `Ready` a new
`lastTransitionTime` (see [usage](./usage.md#fixed-in-0960-one-failed-read-no-longer-restarts-the-hour-before-createrefusedpersistently)).

CRs whose `Synced` is not `True`:

```sh
for r in $(kubectl api-resources --api-group=azuredevops.krateo.io -o name | grep -v 'configurations$'); do
  kubectl get "$r" -A -o json
done | jq -r '.items[] | . as $o
  | select(any(.status.conditions[]?; .type=="Synced" and .status!="True"))
  | [$o.kind, $o.metadata.namespace, $o.metadata.name,
     ([.status.conditions[] | select(.type=="Synced")][0] | .reason + ": " + (.message // ""))] | @tsv'
```

A controller's log, one deployment per kind (`deploy/ado-<kind>-controller`, in `krateo-system` in
the soak):

```sh
kubectl -n krateo-system logs deploy/ado-<kind>-controller --since=1h
```

The condition message never carries Azure DevOps' response body, by design (it would be readable by
anyone who can `get` the CR). The body is logged by the controller at INFO: look for
`vendorResponse` in the log (see [usage](./usage.md#fixed-in-0230-a-feed-re-applied-while-its-name-is-reserved-completes-by-itself)).

## Alerts

A1 to A9 are the 1.8.3 soak values. They are carried to 1.11.0 unchanged and were not re-derived on
1.11.0 (no soak was run there). The numbers have not been changed.

| # | Signal | Alert when | Baseline in the clean window (61.8 h) | How the threshold was derived |
|---|---|---|---|---|
| A1 | Controller container restarts | any increase | 13 restarts, all inside one 3.5-minute window (2026-12-07 07:55 to 07:59Z); 0 in the other 61 of 62 hours | baseline outside that one window is 0, so alert on any |
| A2 | `oasgen-provider` restarts and OOM kills | any increase / any `OOMKilled` | 0 restarts, 0 `OOMKilled` flags on any pod | baseline 0, so alert on any |
| A3 | Controller Deployment unavailable | 0 available replicas for 10 min | all 19 pods Ready 52 to 238 s after a rollout (the upper figures are inflated by a harness defect, FINAL-REPORT K2); every pod Ready within 305 s of a node drain | 10 min is about 2 x the largest value seen; a chosen margin, not a measured limit |
| A4 | `Ready=False` with a *failed* reason (list below) | any CR, immediately | 0 of 20 944 readings | baseline 0, so alert on any |
| A5 | `Ready` not `True`, any reason | the same CR for more than 10 min | 5 readings in 748 samples, each one sample long, 0 to 3 s after a spec edit started; none in the next sample | longest episode was shorter than one sample; 10 min exceeds both the 240 s edit bound used in the soak and the largest sample gap (491 s); a chosen margin |
| A6 | `Synced` not `True` | the same CR for more than 10 min | 0 of 20 944 readings | baseline 0; 10 min as A5 (one 503 produces a short `Synced=False/ReconcileError`) |
| A7 | Warning events by reason | per reason, table below | 300 events in 53 of 62 hours, 6 reasons | per reason, below |
| A8 | Controller `ERROR` log lines | more than 4 in an hour (fleet total), and any `ownership lease` line | 40 lines (0.65/h); first 24 h 1.00/h, last 24 clean h 0.50/h; max 4 in any hour once the K4 window is removed; 15 in the K4 hour | above the highest hour seen outside the one named disturbance; the lease line has baseline 0 outside that disturbance |
| A9 | REST-call errors | more than 2 in an hour (fleet total), and any 401 or 403 | 12 in 61.8 h (0.19/h): 11 on read, 1 on update, 0 create, 0 delete; max 2 in an hour; 0 authentication failures | above the highest hour seen; authentication baseline 0 |

### A1, A2, A3: pods (PromQL, standard kube-state-metrics series)

```promql
# A1: any controller container restart. The pod name pattern is the one the soak measured.
increase(kube_pod_container_status_restarts_total{namespace="krateo-system", pod=~"ado-.+-controller-.+"}[10m]) > 0

# A2: oasgen-provider restarted, or any container in the namespace was OOM killed
increase(kube_pod_container_status_restarts_total{namespace="krateo-system", pod=~"oasgen-provider-.+"}[10m]) > 0
kube_pod_container_status_last_terminated_reason{namespace="krateo-system", reason="OOMKilled"} == 1

# A3: a controller Deployment has no available replica for 10 minutes
kube_deployment_status_replicas_available{namespace="krateo-system", deployment=~"ado-.+-controller"} < 1
# with: for: 10m
```

`ado` in these patterns, and in `deploy/ado-<kind>-controller`, is the release name. Put yours if it differs.

- **Planned rollouts and drains do not trip A1.** Across 10 controller rollouts and one node drain
  (11 windows) no restart count increased inside a window: the pods are replaced, not restarted.
  The same increase rule over the `restartCount` series did flag the planted crash-loop control pod
  (12 restarts) in the soak, so the rule is sensitive to a real crash loop.
- **What the 13 restarts were is not known.** Thirteen controllers (every controller pod on 2 of the
  3 nodes, 13 of 217 pod lives) restarted once each between 07:55:59Z and 07:59:32Z on 2026-12-07,
  while the in-cluster path to the API server was being reset and refused (`Cannot read or write the
  ownership lease ... connection reset by peer` / `connection refused`; the 6 controllers on the
  unaffected node logged the first and did not restart). The probe did not capture the previous
  container's termination reason, so **the cause is unknown**: it was not OOM, not node pressure and
  not the outage that came 38 h later, and it is not established whether the controllers should have
  survived it. Treat A1 as "a controller exited"; the soak cannot tell you more.
- **When A1 fires, capture what the soak did not**, before the pod is replaced:
  `kubectl -n krateo-system get pod <pod> -o jsonpath='{.status.containerStatuses[*].lastState.terminated}'`
  and `kubectl -n krateo-system logs <pod> --previous`.
- After a restart, the soak found 28 of 28 CRs `Ready` and no create call, event or id change in all
  10 rollouts: a restart does not by itself duplicate objects (see the
  [log](./log.md) and [usage](./usage.md) for the creates that can).

### A4, A5, A6: CR conditions (no metric; `kubectl` queries)

A4, failed-verdict reasons per oasgen-provider 1.8.3's `ready-reasons.json` (verdict `failed`; at 1.11.0 the 12 of these that this repo defines are `failed` in `ready-reasons.md:86-111`, and the 5 runtime-owned ones, `CreateNotDeclared`, `CreateOutcomeUnknown`, `CreateOutcomeUnanswerable`, `CreateOutcomeUnresolved` and `DeletionWaitsOnCreateOutcome`, keep their 1.8.3 verdict because their 1.11.0 table lives in `unstructured-runtime` and was not read;
1.16.0 source: the 17 `Ready` rows this repo owns are in `ready-reasons.md:98-125`, and the one new `failed` row is `PaginationNotWalkable`, line 118, so add it to the list below when running 1.16.0; `PaginationTotalContradicted` is `converging` and does not belong to A4):
`CreateRefusedPersistently`, `DriftNotConverging`, `SpecChangeNoUpdateVerb`,
`SpecChangeOutsideCompareScope`, `CreateUnreachable`, `CreateFailed`, `UpdateFailed`,
`AuthorizationDenied`, `NoIdentifierRecorded`, `NoCreateVerbDeclared`, `CreateNotDeclared`,
`CorrelationTokenMissing`, `DispatchedButNotObserved`, `CreateOutcomeUnknown`,
`CreateOutcomeUnanswerable`, `CreateOutcomeUnresolved`, `DeletionWaitsOnCreateOutcome`. Use the
quick-triage query and keep rows whose reason is in that list.

The soak produced none of them, so for these reasons the threshold "any" rests on a baseline of
zero and **no detection control was run for them in the soak**; the usage notes measure several of
them in separate runs (linked per reason below).

The reasons that the soak did see and that are expected after a spec edit are `Updating` (4
readings) and `Pending` (1 reading, a `TeamProject`). `Creating` was also read on CRs that were
being created at the start of the run, outside the window. These are what A5 is sized for. Two cases
in the other pages will legitimately trip A5 and are not faults: a `Feed` re-applied while its name
is reserved stays `Creating` for as long as the old feed is in the recycle bin, and a create that
Azure DevOps refuses reads `Creating` while it is retried each resync, until `CreateRefusedPersistently`
is reported after 1 h.

### A7: Warning events

```sh
kubectl get events -A --field-selector type=Warning
```

| Reason | Total | Mean/h | Max in an hour | Hours with any | Alert | Basis |
|---|---|---|---|---|---|---|
| `UnmodelledKeysPresent` | 158 | 2.56 | 8 | 51 of 62 | more than 8 in an hour | highest hour seen. It is an announcement, not a fault: [usage](./usage.md) counts 20 per 25-kind live install, and in the soak it recurred in 51 of 62 hours |
| `KubeletConfigDriftDetected` | 60 | 0.97 | 18 | 5 of 62 | do not alert | a node event that recurs every 12 h (FINAL-REPORT K4); not written by the provider |
| `Unhealthy` | 36 | 0.58 | 18 | 5 of 62 | more than 2 in an hour outside a planned drain | 18 of the 36 are the node drain, 14 the K4 window; the other 4 occurred singly or in pairs (max 2 in an hour) |
| `BackOff` | 34 | 0.55 | 34 | 1 of 62 | any | all 34 are from the planted crash-loop control pod, in the first 45 minutes; 0 afterwards, so the baseline for the product is 0 |
| `CannotObserveExternalResource` | 11 | 0.18 | 2 | 9 of 62 | more than 2 in an hour | highest hour seen; each is a failed read of Azure DevOps (503 or connection reset in the retained log lines) |
| `CannotUpdateExternalResource` | 1 | 0.02 | 1 | 1 of 62 | more than 1 in an hour | highest hour seen; baseline is one |
| any other reason | 0 | 0 | 0 | 0 of 62 | any | baseline 0 in the window |

The Warning table above is the 1.8.3 baseline; the event counts per reason were not re-read on 1.11.0
(the live regression ran deliberate triggers, so its counts are not a baseline). In the final Event
snapshot of that run the Warning reasons were `CannotObserveExternalResource`, `UnmodelledKeysPresent`,
`CannotCreateExternalResource`, `CannotUpdateManagedResource`, `CannotUpdateExternalResource`,
`ResourceDeleted` and, from the race arm below, `ResourceCreated` and `OrphanedExternalResourcePossible`.
No reason outside the table above is new to the provider except those two, which are the ones the
orphan section below describes.

#### The orphaned-object Warning (`ResourceCreated`), six kinds

A different Warning: when a create reached Azure DevOps but the status write after it failed, the
controller records a `ResourceCreated` Warning Event. The six kinds without `findby` (`CheckTask`,
`GitPush`, `PolicyBuildValidation`, `PolicyRequiredReviewers`, `PolicyStatus`, `Run`) have no route to
find the object again, so the object is orphaned. It was not seen in the soak (0 such events; the soak
did not deploy `Run`). Its message, by version:

- **1.8.3:** "the external resource was created but its status could not be written (<error>); the
  create will not be retried and status will be repopulated on the next reconcile". The last clause
  does not hold for these six kinds. (Source: oasgen-provider tag 1.8.3, `restResources.go:1597`.)
- **1.11.0 (read from the 1.11.0 source, and observed on a cluster on `PolicyStatus`):** "the external resource was
  created but its status could not be written (<error>); the create will not be retried and status
  will NOT be repopulated, because every get/findby of this kind is addressed by a field only the
  create's response records: the external resource is ORPHANED. Find it at the vendor and either
  reconcile it manually or delete it" (`restResources.go:1688-1692` at tag 1.11.0). The controller
  log line in the same branch changes with it (`restResources.go:1684-1687`). The other kinds keep the
  1.8.3 text on 1.11.0 (`restResources.go:1677-1682`, `hasRecoveryRoute`). Measured on 1.11.0 on
  `PolicyStatus`, with a status-write race planted on 5 CRs: all 5 lost the race, and each showed the
  1.11.0 Warning text above (0 showed the 1.8.3 text), the ORPHANED controller log line,
  `Ready=False/NoIdentifierRecorded` with no `status.id`, and exactly 1 policy at Azure DevOps; each
  CR, when deleted, also produced an `OrphanedExternalResourcePossible` Warning. The other five kinds
  were not run.

Match on the reason `ResourceCreated` and the type `Warning`, and on "ORPHANED" in the message on
1.11.0. For what to do, see `NoIdentifierRecorded` below.

Counts are Warning events newly seen per sample, bucketed by the sample time (300 s resolution).
Two limits. First, the harness recorded event **reasons**, not the objects they were about, so a
reason that is shared with a non-provider object (`Unhealthy`, `BackOff`) is attributed from the
FINAL-REPORT's timeline, not from the object. Second, **a CR stuck at `CreateOutcomeUnknown` emits no
Warning event** (oasgen-provider#967: the API server refuses the event for exceeding its message
limit; see [usage](./usage.md#known-issue-a-create-interrupted-by-a-network-error-can-leave-a-cr-stuck)).
Events cannot stand in for A4.

The reasons seen in the first sample, taken while the cluster was being created (`FailedScheduling`,
`FailedMount`, `FailedCreate`, `SchemaWarnings`, `UnsupportedSecuritySchemes` and others), are install
noise, were taken before *t0*, and are not part of the baseline.

### A8, A9: controller logs

The controllers log JSON, one line per event; errors have `"level":"ERROR"`. No log metric exists in
the chart; count in your log pipeline, or by hand:

```sh
kubectl -n krateo-system logs deploy/ado-<kind>-controller --since=1h | grep -c '"level":"ERROR"'
```

What the 40 `ERROR` lines in 61.8 h were (the harness retained the text of 35 of them as JSON, plus 3
`leaderelection` lines in klog format, and not the remaining 2):

| Message | Lines | Cause where the line states one | Hours with any |
|---|---|---|---|
| `Cannot read or write the ownership lease; this controller does not reconcile until it can` | 12 | 6 `connection reset by peer`, 6 `connection refused`; all inside the K4 window | 1 |
| `Performing REST call` | 11 | 6 `connection reset by peer`, 4 `unexpected status: 503`, 1 cut before the cause | 9 |
| `Cannot observe external resource` | 10 | 4 `unexpected status: 503`; 6 cut before the cause (each retained line stops at 600 bytes, inside `making request: Get ...: read tcp`) | 8 |
| `Cannot update external resource` and `Updating status` (a status write that lost to a newer one) | 1 each | `Cannot update` cut before the cause | 1 each |

The harness's REST-error counter, per verb: 11 on read, 1 on update, 0 on create, 0 on delete, and 0
authentication failures. A 401 or a 403 never occurred in the window (the PAT force-sync at +28.8 h
caused none). A 403 produces `AuthorizationDenied` (see below).

## What to do for each Ready reason

**Where the verdicts come from, by version.**

- **1.8.3:** `go/rest-dynamic-controller/docs/ready-reasons.json` carries `verdict` and `terminal` on
  every row (37 rows, all `writer: RDC`). It is the gated source for that tag (the oasgen-provider
  tests check it against the code). The repo-root `docs/rdc-ready-reasons.md` is an ungated prose copy:
  it says "converging" for `CreateRefusedPersistently` and `DriftNotConverging`, and it is stale.
- **1.11.0 (read from the 1.11.0 source, not run):** `ready-reasons.json` no longer carries `verdict`
  or `terminal` on its rows (`schemaVersion` 1; its `_fields` block, `ready-reasons.json:7-31`, says
  verdict "is a READER's classification" and "terminal" is "Not a row key in v1"). They live in
  `go/rest-dynamic-controller/docs/ready-reasons.md`: the verdict table at lines 86-111
  (`Ready/CreateRefusedPersistently` is `failed` at line 98) and the `terminal` section from line 113
  (the table of `ours` against plumbing from line 161; `Ready/CreateRefusedPersistently` is at line 174). That file holds the 16
  `Ready` rows this repo defines; the 12 `Ready` reasons and 6 `Synced` reasons that
  `unstructured-runtime` defines are named in `_inheritedFrom` (`ready-reasons.json:201`,
  `unstructured-runtime` v1.45.2) and their verdicts are in that repo's file, which was not read for
  this page. The runbook entries below for those reasons keep the 1.8.3 verdict and say so.

Do not derive the verdict from `clearsBy`: it says what clears a row, not the verdict word.
"Terminal" is a classification: no retry, reconcile or passage of time clears it, so a person or a
definition change must. At 1.11.0 `ready-reasons.md` states that no waiter is known to consume it
and that `kubectl wait` behaves the same either way (measured upstream on 1.8.6 and 1.8.7, `ready-reasons.md:122-134`).

### The reason set, 1.8.3 to 1.11.0

Compared row by row (by `type` and `reason`) between the two tags' `ready-reasons.json`. Source: the
two JSON files; the 1.11.0 line numbers are cited per row.

- **Removed: none.** Nothing that 1.8.3 listed is gone from the code.
- **Moved, not removed: 18 rows.** 12 `Ready` reasons (`Unavailable`, `Creating`, `Deleting`,
  `Available`, `ReconcilePaused`, `ObserveFailed`, `CreateOutcomeUnknown`,
  `CreateOutcomeUnanswerable`, `CreateOutcomeUnresolved`, `DeletionWaitsOnCreateOutcome`,
  `CreateNotDeclared`, `UpdateNotDeclared`) and 6 `Synced` reasons (`ReconcileSuccess`,
  `ReconcileError`, `ReconcilePaused`, `ReconcileDeferred`, `ManagementPolicyInvalid`,
  `DeletionPolicyInvalid`) are no longer rows of this repo's file. They are named under
  `_inheritedFrom` (`ready-reasons.json:201`), owned by `unstructured-runtime` v1.45.2. They are still
  written by the 1.11.0 controller. The `Observed` and `ResolverDigestRecorded` rows are unchanged.
- **Added: 5 rows**, all outside `Ready`, in `_nonReadyRows` (`ready-reasons.json:114`):
  `Synced/CreateFailed` (line 116) and the four `UpdateBodyComplete` rows (lines 139 to 170). **No
  new `Ready` reason was added.** Because they are not on `Ready`, no `Ready=False` alert (A4, A5) can
  see them; the query for them is in "The `UpdateBodyComplete` condition" below.
- **Re-keyed:** 1.8.3's `AuthorizationDenied` and `NoCreateVerbDeclared` appear at 1.11.0 as `Ready`
  rows (and, for `AuthorizationDenied`, also `Synced`), as the runbook already said.
- **Classification fields:** every row lost `verdict` and `terminal` from the JSON and gained
  `clearsBy` where `status` is not `True`. The verdict of each of the 16 `Ready` rows the file still
  holds is the same at 1.11.0 (`ready-reasons.md:86-111`) as at 1.8.3. The `terminal` classification
  of several rows differs; see the next subsection.

### `terminal` classification, 1.8.3 to 1.11.0

Compared with 1.8.3's `terminal` values: at 1.8.3 `CreateRefusedPersistently` was `terminal: false`;
at 1.11.0 `ready-reasons.md:174` classifies it **terminal: true**, "by DECISION, not by derivation"
(`ready-reasons.md:188-193`; its `clearsBy` is `undetermined`, routes `outside` and `spec`,
`ready-reasons.json:243`, because the controller keeps re-sending every resync). This is a
**classification change only**. Upstream states that whether any waiter's or controller's behaviour
changed with it is unmeasured (`ready-reasons.md:183-186`), and only `kubectl wait` was measured, as
unaffected. This page makes no claim about behaviour: the reason is still reported while the
controller keeps re-sending the create each resync, as measured on 1.8.3, and nothing here has been
re-measured on 1.11.0.

The same file lists these other rows as terminal at 1.11.0 that 1.8.3's JSON had as `false`:
`SpecChangeNoUpdateVerb`, `SpecChangeOutsideCompareScope`, `CorrelationTokenMissing`
(`ready-reasons.md:183-186`, "four rows flipped" with `CreateRefusedPersistently`), and `CreateFailed`,
`UpdateFailed`, `AuthorizationDenied` (`ready-reasons.md:165-168`; the file does not say in which
release they changed). `DispatchedButNotObserved` is the reverse: terminal at 1.8.3, `false` at 1.11.0
(`ready-reasons.md:172, 201-205`, recoverable). Each is a classification change; none is a claim about
behaviour.

### The reason set, 1.11.0 to 1.16.0

1.16.0 source (read, not run): `ready-reasons.json` and `ready-reasons.md` at tag 1.16.0 compared row
by row with the same files at tag 1.11.0, by `type` and `reason`. Both files are schema v1.

- **Removed: none. Changed: none.** The 27 rows of 1.11.0 are present at 1.16.0 with identical fields.
- **Added: 4 rows**, 31 in all. Two are `Ready` reasons: `PaginationNotWalkable` (`ready-reasons.json:328`,
  verdict `failed`, `clearsBy: spec`) and `PaginationTotalContradicted` (`ready-reasons.json:335`,
  verdict `converging`, `clearsBy: undetermined`; `ready-reasons.md:118-119`). Two are not on `Ready`:
  `RequestBodyAddressable/SpecFieldNotSendable` (line 188) and `UpdateBodyComplete/UpdateBodyFieldsUnsendable`
  (line 180). The notes are at `ready-reasons.md:257-277`.
- **Inherited reasons grew.** `_inheritedFrom` now names `unstructured-runtime` **v1.51.1** (1.11.0:
  v1.45.2) and lists 14 `Ready` names and 7 non-`Ready` rows. New names: `Ready/CreateWithheldByPolicy`,
  `Ready/NotObserved` and `Synced/NotObserved`. Their rows are in that repo's `docs/ready-reasons.md`
  at v1.51.1, read for this page: `CreateWithheldByPolicy` (`Ready=False`, `clearsBy: undetermined`:
  create is withheld because the object's `krateo.io/management-policy` does not allow it; routes are an
  annotation edit, or the resource being created outside Krateo and observed) and `NotObserved`
  (`Ready=Unknown`, `clearsBy: controller`: the runtime retracted a verdict it had written and has no
  current one; the next pass replaces it; consumers read it as converging). Their verdict words were
  not read from a rollup, so no verdict is claimed for them here.
- **Which can occur with this chart.** `PaginationNotWalkable` and `PaginationTotalContradicted` need a
  findby `pagination` block. At 0.28.0 five kinds declare one: `Environment`, `Group`, `Pipeline` and
  `TeamProject` (continuationToken) and `PullRequest` (offsetLimit, new in 0.28.0). Whether any of them
  ever writes either reason is **not measured**.
- **The A1 to A9 thresholds.** Nothing in the 1.16.0 tables changes a definition of A1 to A9. Two
  effects are not measured: a `PullRequest` observe can now issue several list calls per pass instead of
  one, which can move the REST-call counts that A8 and A9 read, and every status gains
  `status.conditions[].observedGeneration` (`docs/log.md` at 1.16.0, PR #1278). No baseline for either
  exists. The live regression on 1.16.0 (2026-12-19) did not count REST calls, so A8 and A9 were not re-derived;
  it only showed that `$skip` and `$top` are honoured on a 92-item `PullRequest` list.
- **Not a reason change, but read before a rollback.** 1.16.0 source (`docs/log.md`, issue 1285; read,
  not run): `oasgen-provider` moves provider-runtime to v1.34.0 and the default finalizer becomes
  `managedresource.krateo.io/finalizer`. After running 1.16.0, roll back only to an oasgen-provider whose
  provider-runtime is v1.27.0 or newer: 1.8.2, 1.8.3, 1.11.0 and 1.15.0 (their `go.mod`). On 1.8.1 and
  older (provider-runtime v1.21.1; chart 0.24.0 and older) deletes hang in `Terminating` with no event.
  The log entry also says "older than v1.28.0", which disagrees with its own statement that v1.27.0
  understands both names; v1.27.0 is used here. This chart's pin is not affected by a forward upgrade.

**Which of these can occur with this chart:** none of the chart's RestDefinitions declares a
`dispatch` verb (searched `chart/templates`), so `CorrelationTokenMissing` and
`DispatchedButNotObserved` cannot be written for its kinds. They are listed for completeness.

### Healthy (`Ready=True`)

- **`Available`**: normal. 20 939 of 20 944 readings in the soak.
- **`AssumedUpToDate`**: the controller assumed the resource is up to date without a successful
  read of it (the no-`findby` path, oasgen-provider#709). Match it as well as `Available` when you
  count healthy CRs. The path that assumes because a response had no body still reports `Available`
  and says so only in its message ([usage](./usage.md#upgrading-oasgen-provider-to-160), 0.73.0 entry).
  0 readings in the soak.
- **`ReconcilePaused`**: listed as healthy on `Ready`, with `Synced=False/ReconcilePaused`. Not
  measured here, and the sources read do not say what pauses it; look in the unstructured-runtime
  documentation.
- **`UpdateNotDeclared`**: listed as healthy and terminal. Per the source, the runtime withholds
  Update because the definition declares no update verb at all. Not measured.

### Converging (not failed, expected to clear)

- **`Updating`**: an update was issued and the next observe decides whether it took. Measured: 4
  readings in the soak, each one sample long, cleared at the next sample; spec edits converged in
  median 14.7 s, max 58.0 s. If it lasts past 10 min (A5), look at the controller log for the update's
  error and at the CR for `DriftNotConverging`. Further remedies: not measured.
- **`Pending`**: a referent the spec names has not resolved yet (the message names it), or an
  async create or update is in flight. Measured: 1 reading, a `TeamProject` 2 s after an edit began,
  cleared at the next sample. The source warns that two of the four code paths that set it never
  clear by themselves (a lookup whose referent never appears, for example a typo). If the message
  names a referent, create it or correct the name in the spec. Not measured beyond that. A `Queue` that
  stays `Pending` while its controller logs `External resource is up to date` is the #1302 latch (fixed in 1.17.0, not expected there) in
  [A Queue created by pool name](#a-queue-created-by-pool-name-oasgen-provider508-1302-fixed-upstream).
- **`Creating`**: the runtime's reason for a create. It does **not** mean a create is in flight: a
  healthy resource can read `Creating` until the next resync. If it stays, read `Synced`: a
  `ReconcileError` means the create is being refused, and the vendor's answer is in the controller log
  (`vendorResponse`). A refused create that never succeeds becomes `CreateRefusedPersistently` after
  1 h. For a `Feed` whose name is reserved, see
  [the Feed section of usage](./usage.md#fixed-in-0230-a-feed-re-applied-while-its-name-is-reserved-completes-by-itself).
- **`Deleting`**: the delete is in progress. A delete that fails keeps the finalizer and
  `Ready=False/Deleting` carrying the vendor error, with `Synced=False/ReconcileError` (per oasgen-provider's reason table, citing unstructured-runtime#125). Look at the error in the CR and the controller log. Whether
  removing the finalizer is safe is **not measured**, and a forced removal can leave the Azure DevOps
  object behind (see [Kinds that can leave an object behind](./usage.md#kinds-that-can-leave-an-object-behind-in-azure-devops)).
- **`Unavailable`**: the runtime's reason when the controller cannot reach or read the resource.
  Not measured on its own; read the `Synced` message and the controller log.
- **`ResourceNotUpToDate`**: a Secret that the update mapping references has changed since the last
  successful write, so its value must be pushed to Azure DevOps. It clears by itself when the update
  succeeds. The four `ServiceEndpoint*` kinds are the ones that reference a Secret
  ([usage](./usage.md#upgrading-oasgen-provider-to-160), 0.65.0 entry). The PAT force-sync (K5) is a
  different thing and caused no `ResourceNotUpToDate`. If it persists, the update is failing: read
  the log.
- **`ObserveFailed`** (`Ready=Unknown`): one read of Azure DevOps failed (a 503, for example). It is
  momentary and the controller keeps retrying. The soak logged 11 failed reads and never caught the
  state at its 300 s sampling. If it persists, treat it as A9.

### Failed, but retried

- **`PaginationTotalContradicted`** (1.16.0 source; `converging`, `clearsBy: undetermined`): a findby's
  declared total equalled the first page's item count and the next page was non-empty, so the "total" is
  a per-page count. A server that clamps the page size produces this from a correct definition, so the
  next observe can clear it with nothing edited. If it stays, the declared total is wrong. Not measured.

- **`CreateRefusedPersistently`** (classified terminal at 1.11.0, not at 1.8.3; a classification change only, see above): Azure DevOps has refused the create for an hour; the controller keeps
  re-sending it each resync (about 6 refused calls per CR per cycle, no taper, measured by a
  consumer; see the source comments) and `Synced=False/ReconcileError` carries the error.
  Read the vendor's answer in the controller log (`vendorResponse`) and correct the spec or the
  Azure DevOps side that causes the refusal; the controller re-sends on every resync. **Measured:** the reason is reported from the `krateo.io/create-refused-since`
  annotation, so a 503 no longer restarts the hour (oasgen-provider 0.96.0, see
  [usage](./usage.md#fixed-in-0960-one-failed-read-no-longer-restarts-the-hour-before-createrefusedpersistently)).
  Not measured: deleting the CR in this state; do not, if the object may exist (see
  `NoIdentifierRecorded`).
- **`CreateOutcomeUnknown`**: the controller cannot tell whether a create landed, so it neither
  re-sends nor clears. Two causes, two remedies, both **measured**:
  - a kind **with `findby`** (15 kinds) after a create interrupted at the network level
    (oasgen-provider#901, open). Find the object in Azure DevOps first. If it does not exist,
    remove the annotation: `kubectl annotate <kind> <name> krateo.io/external-create-pending-`;
    on a CR put into the state by hand the CR was `Ready=True` 12 s later (0.90.0) with one object. If it exists, **do not** remove it
    (that sends the create again); compare the identifying fields and report the mismatch. A delete
    that waits is released by removing the annotation in about 1 s, and the object, if the create
    landed, stays. Full text: [usage](./usage.md#known-issue-a-create-interrupted-by-a-network-error-can-leave-a-cr-stuck).
  - a kind **without `findby`**, after a lost create response (`CheckTask`, `GitPush`, `PolicyBuildValidation`,
    `PolicyRequiredReviewers`, `PolicyStatus`, `Run`; from 1.8.0 these report `CreateOutcomeUnanswerable`
    instead): find the object, then write its id into the field the kind's `get` reads, with
    `kubectl patch <kind> <name> --subresource=status --type=merge -p '{"status":{"id":<id>}}'`
    (`status.pushId` on `GitPush`: not measured). Without `--subresource=status` the API server accepts
    the patch and drops it. Measured `Ready=True` about 3 minutes later, with no new object, on
    several releases (see the Run entries in [usage](./usage.md#upgrading-oasgen-provider-to-160)).
- **`CreateOutcomeUnanswerable`**: from 1.8.0 the name for the case above on the six kinds without
  `findby`. `Ready=False`, never escalates ([usage](./usage.md#upgrading-oasgen-provider-to-181)).
  Remedy: the `status` patch above is the measured remedy for the same state under the old reason
  `CreateOutcomeUnknown`; it was **not measured under this reason name**.
- **`CreateOutcomeUnresolved`**: a `findby` kind's `CreateOutcomeUnknown` after the 15 minute bound,
  with a Warning event. Measured on a `GitRepository` (1.4.0): 105 s after the bound, within one
  resync, stayed for the 300 s observed. Same procedure as `CreateOutcomeUnknown` above; the remedy
  was **not measured under this reason name**.
- **`DeletionWaitsOnCreateOutcome`**: the CR is being deleted while its create's outcome is unknown. From 1.26.1 the
  message also offers `krateo.io/deletion-policy: orphan`, which releases the CR without calling Azure DevOps and keeps
  whatever exists there (source-read, not measured).
  The finalizer is held with no time bound. Measured on 1.4.0: removing
  `krateo.io/external-create-pending` released it in 1 s and kept the Azure DevOps object. Look for
  the object first; delete it yourself if you do not want it.
- **`NoIdentifierRecorded`**: the create succeeded but no identifier was recorded, so the object
  exists with nothing pointing at it. **Do not delete the CR** (that leaves the object behind).
  Find the object and adopt it by writing its id into the status field (measured on `PolicyStatus`,
  0.72.0 to 0.76.0), or remove it in Azure DevOps. [Usage](./usage.md#kinds-that-can-leave-an-object-behind-in-azure-devops)
  has the per-kind list endpoints and the steps. In the soak: 0 CRs. On 1.11.0 it was measured on
  `PolicyStatus` in a planted status-write race, 5 of 5 CRs (see the orphaned-object Warning above).

### Failed, will not clear on its own

- **`PaginationNotWalkable`** (1.16.0 source; not in 1.8.3 or 1.11.0; `failed`, `clearsBy: spec`):
  a findby's `pagination` block is misdeclared (the generator's `NewPaginator` refused it, a
  `pageNumber` block has no declared end signal, or a `response.body` declares no total path), so the
  search is refused on every pass. It is written for declaration errors only, never for a header missing
  from one response or an exhausted `maxPages`. The remedy is a RestDefinition change; check
  `status.schemaWarnings` and the chart's `pagination` block for the kind. Not measured.
- **`SpecChangeNoUpdateVerb`**, **`SpecChangeOutsideCompareScope`**: a spec edit this kind cannot
  apply (no update verb, or the field is outside the kind's `compareScope`). Nothing was sent to Azure
  DevOps. **Revert the edit**: `Ready` cleared in 7 s when measured (run d1055). Or change the kind
  in the RestDefinition (declare an update verb, or widen `compareScope`). The message names the
  field and the generation. Measured on 1.11.0 on three create-only fields of `updatable` kinds
  (`TeamProject.capabilities`, `PullRequest.sourceRefName`, `PullRequest.targetRefName`): editing each
  after creation gave `Ready=False/SpecChangeOutsideCompareScope` with the field named in the `Ready`
  message, and Azure DevOps unchanged. No Event named the field; the controller log did.
  `GitRepository.parentRepository` was not measured (the arm's vendor probe failed). An edit made before an upgrade to 1.8.1 is not reported
  ([usage](./usage.md#upgrading-oasgen-provider-to-181)). Measured case: `Queue`,
  `spec.authorizePipelines` edited after creation. `Synced` stays `True`.
- **`DriftNotConverging`**: the same difference has been reported and the same update issued five
  checks in a row; the controller stops issuing it. At most 4 updates were sent (measured by two
  fleets, per the upstream document). The message names the field and the usual remedy: a
  `responseTransform` on the observe verb in the RestDefinition, a request/response shape
  divergence. The count in the message is checks, not writes. On this chart it was measured as a
  consequence of a fractional `validDuration` on 0.92.0 and 0.93.0 (fixed in 0.94.0). Other
  remedies: not measured.
- **`AuthorizationDenied`** (also on `Synced`): Azure DevOps answered 403 and the response carried no
  retry signal. The request is tried again on every resync, so granting the permission is enough (1.26.1 source; up to
  1.26.0 the event and log line say it will not be retried). Per the source, the remedy is a credential or
  policy change: check the PAT's scopes for the kind and rotate it (with a Microsoft Entra token: the identity's permissions). The reason names the verb; the
  vendor's explanation is in the controller log, not the condition. A 401 is deliberately not in this
  family. **Not measured**: the soak saw no 403, and no run in these docs produced one.
- **`CreateFailed`**, **`UpdateFailed`**: the verb was attempted and cannot succeed as declared; per
  the source the only cause today is an endpoint the host policy refuses (an allowlist), which
  an operator clears by editing the allowlist or the definition. The request is tried again on every resync (1.26.1
  source). Not measured.
- **`CreateUnreachable`**: the kind's only write verb is a create, and its `findby` matches, so no
  pass can reach the create. A declaration fault: change the RestDefinition (identifiers the
  `findby` response does not carry, or a `dispatch` verb). Not measured.
- **`NoCreateVerbDeclared`** (also on `Synced`), **`CreateNotDeclared`**: the OAS declares no create
  verb, so an absent resource cannot be created. A declaration fault: add a create verb, or
  create the object by hand and let the CR observe it. Not measured.
- **`CorrelationTokenMissing`**, **`DispatchedButNotObserved`**: dispatch verbs only; none of this
  chart's kinds declares one.

### A Queue created by pool name (oasgen-provider#508; #1302 fixed upstream)

The failure below was **measured** on oasgen-provider 1.16.0 (disposable GKE cluster, 2026-12-19). The
#1302 part is read from the `Queue` RestDefinition, the oasgen-provider 1.16.0 source and its `docs/log.md`,
and was not measured. `Queue` is the one
kind of this chart with a `dependentLookup`, and the lookup (`poolId`) is referenced only by the
`create` field mapping, not by `get` or `findby`.

- **Today: it fails loudly (#508), measured.** The lookup cannot send `api-version`, so its request fails.
  Final conditions: `Ready=False`/`Creating` and `Synced=False`/`ReconcileError`, message `create failed:
  running dependent lookups: dependent lookup "poolId" (GET /{organization}/_apis/distributedtask/pools):
  missing query parameter: api-version`. `krateo.io/external-create-failed` was set;
  `krateo.io/external-create-not-requested` was never set (18 of 18 samples over 5 minutes); no queue was created
  at Azure DevOps. A control `Queue` with `spec.pool.id` for the same pool reached `Ready=True`. Read from the
  source: `lookup_runner.go:366` builds the typed referent-missing error only when a lookup found no
  matching item, and the create path (`restResources.go:2080`, dispatch path `:1901`) branches only on
  that type; any other lookup error is an ordinary create error. Recognise it: `Ready=False`, a Warning
  event, a controller ERROR line naming the lookup, and `krateo.io/external-create-failed`;
  `krateo.io/external-create-not-requested` is not set, so nothing latches. Remedy: set `spec.pool.id`.
- **The #1302 stall: fixed in 1.17.0, not expected there.** Source-read: it exists on 1.16.0 for a `Queue`
  applied before its pool, but `spec.pool.name` cannot reach it there; it was fixed after 1.16.0 in
  oasgen-provider f441413 (#1307) and is released in 1.17.0. The 1.17.0 regression did not exercise it (no
  resource was in that state), and #508 was not re-measured on 1.17.0 (upstream issue still open). Reasoned:
  releases are cut from `main`, so the release that fixes #508 is expected to carry it (exception: a
  maintenance release from an older tag). **If you ever see it**, for example on a build with the #508 fix but not f441413: `Ready=False`
  with reason `Pending` while the controller logs `External resource is up to date` indefinitely, for a
  queue never created; `kubectl delete` wedges, reporting `DeletionWaitsOnCreateOutcome`; no error is
  logged. Which annotations a latched `Queue` carries was not read from the controller's write sites and
  is **not pinned down**. Two clearing routes, quoted verbatim from oasgen-provider 1.16.0 `docs/log.md`:

  > | route | effect |
  > |---|---|
  > | remove `krateo.io/external-create-pending` | does **not** enter create recovery, so it cannot dispatch a second create |
  > | remove `krateo.io/external-create-not-requested` | enters create recovery; before runtime v1.51.1 that could dispatch a second create |
  >
  > **Confirm the external resource does not exist before clearing either.** On POST-created kinds a second
  > create can attempt a duplicate. Against Keystone 29.1.0 every such duplicate was refused with 409,
  > leaving one object -- but that refusal is **Keystone's own uniqueness rule, not a guarantee from this
  > chart, which pins no Keystone version**. Verify the object count at the vendor after clearing rather than
  > assuming either outcome.

  Confirm in Azure DevOps that no queue with that name exists in the project first. Which route to
  prefer for a `Queue` was not measured.
- **`spec.pool.id` avoids both**: the lookup is guarded by `customResourceFieldAbsent spec.pool.id` and
  never runs. The usage page has the
  [known issue](./usage.md#known-issue-a-queue-created-by-pool-name-does-not-work-today-oasgen-provider508).

### A controller can miss a rollout after an `rdc.env` change

Measured once (n=1) on oasgen-provider 1.16.0, disposable GKE cluster, 2026-12-19; cause not known, reported
upstream. After adding and then removing an `rdc.env` entry, all 25 controller ConfigMaps changed each time. On
the first change 24 of 25 controller Deployments rolled; for `CheckRequiredTemplate` the Deployment generation
advanced but no new ReplicaSet appeared, so the controller kept the previous environment until the second change
rolled it. The second change rolled 25 of 25. On 1.11.0 both changes rolled 25 of 25.

Re-measured 2026-12-19 (disposable GKE cluster, spot nodes, no node change or preemption during any
repetition; oasgen-provider 1.16.0, chart 0.28.0): the same add-then-remove change repeated 3 times, 6 changes
in all, rolled 25 of 25 controllers every time, so the miss did not reproduce. Overall on 1.16.0: 1 miss in 8
changes. A 42-hour soak on 1.16.0 (chart 0.28.1, 2026-12-19 to 2026-12-21) then made 14 more changes without a miss:
1 miss in 22 on 1.16.0. On 1.17.0 (4 changes) and 1.18.0 (2 changes) there was no miss, too few to call it fixed.
The cause is still not known; upstream ruled out one candidate (an update pass that aborted between
the ConfigMap write and the restart) using the event record, and no other cause is confirmed. On a healthy
change each controller Deployment's `metadata.generation` advances by 2 (spec write, then restart); the one
miss advanced by 1 with no new ReplicaSet. A controller whose Deployment shows no new ReplicaSet and no
`kubectl.kubernetes.io/restartedAt` change did not roll.

- **Check:** after changing `rdc.env`, compare `kubectl get rs` or `kubectl rollout history` per controller
  Deployment before and after; every one should have a new ReplicaSet.
- **Remedy:** for any that did not roll, `kubectl rollout restart deploy/<controller>`.
- **Arm A (#588):** a change to only a Secret name in `rdc.resources` did not restart the controller, in both
  passes, the same as on 1.11.0.

### Deleting an Environment before its checks leaves the check resources stuck

The usage page has the [known issue](./usage.md#known-issue-deleting-an-environment-before-its-checks-leaves-the-check-resources-stuck-measured).

**What happens (measured 2026-12-19, oasgen-provider 1.16.0, chart 0.28.1):**

- If an `Environment` is deleted in Azure DevOps before its checks, Azure DevOps answers every later read or
  delete of those checks with **403** (`AccessDeniedException`, "User does not have required permissions to
  view assignment on the resource") instead of 404.
- The check configurations themselves are already gone: Azure DevOps removes them with the environment.
- The controller cannot confirm the deletion. The check CR keeps its `composition.krateo.io/finalizer` and
  shows `Ready=False`, reason `Deleting`, message `delete failed: verifying deletion via get: unexpected
  status: 403`.
- Measured with `CheckExclusiveLock` and `CheckApproval`, directly against the API.
- A deleted check whose environment still exists answers 404 and deletes normally. So the 403 depends on the
  parent environment being gone, not on the token.
- The four check kinds of the chart are attached to an environment this way: `CheckApproval`,
  `CheckExclusiveLock`, `CheckTask`, `CheckRequiredTemplate`.
- Kubernetes does not order deletes. Deleting the `Environment` CR and its check CRs together, for example
  with `kubectl delete -f` on one file or by deleting a namespace, can hit this.
- **oasgen-provider 1.17.0 does not change this (source, not measured on 1.17.0).** Its faster release of a
  deleting object (unstructured-runtime v1.51.2) applies only when the external resource is observed absent.
  The 403 here is an error, not an observed absence. Source: unstructured-runtime v1.51.2
  `pkg/controller/worker.go`, guard `!observation.ResourceExists && meta.WasDeleted`.

**Avoid it.** Delete the check CRs first and wait until they are gone, then delete the `Environment` CR:

```sh
kubectl delete checkapprovals.azuredevops.krateo.io <name> -n <ns>   # and the other check kinds, if used
kubectl wait --for=delete checkapprovals.azuredevops.krateo.io/<name> -n <ns> --timeout=5m
kubectl delete environments.azuredevops.krateo.io <env> -n <ns>
```

The plurals are `checkapprovals`, `checkexclusivelocks`, `checktasks`, `checkrequiredtemplates` and
`environments`, all under `azuredevops.krateo.io`. Confirm them with `kubectl api-resources --api-group
azuredevops.krateo.io`.

**Recover, if a check CR is already stuck.** This is manual because a 403 alone cannot distinguish "parent
deleted" from "permission lost", so the controller correctly refuses to treat it as gone. Remove the finalizer
only after proving the check is gone:

1. Confirm in Azure DevOps that the environment the check was attached to no longer exists. Its own GET,
   `GET https://dev.azure.com/<org>/<project>/_apis/distributedtask/environments/<environmentId>?api-version=7.1`
   (the api-version of the chart's `Environment` kind), must return **404**. The environment id is the check
   CR's `spec.resource.id` (with `spec.resource.type` `environment`).
2. Optionally confirm in the Azure DevOps UI that the environment is gone.
3. Only then remove the finalizer:
   `kubectl patch <kind> <name> -n <ns> --type=merge -p '{"metadata":{"finalizers":null}}'`.
4. Do **not** do this while the environment still exists, or if its GET returns anything other than 404. A 403
   on the environment itself means a permissions problem, not absence, and removing the finalizer then would
   orphan a live check.

### The `Synced` condition

- **`ReconcileSuccess`**: normal.
- **`ReconcileError`**: the CR is failing. A `Ready` verdict of converging on a long retry does not
  turn into failed with time, so alert on `Synced` and not on the age of `Ready` (A6). The message
  has the reason; the vendor's response body is in the controller log.
- **`ReconcilePaused`**, **`ReconcileDeferred`**: not measured; the sources read do not describe them.
- **`ManagementPolicyInvalid`**, **`DeletionPolicyInvalid`**: the CR carries an invalid management
  policy (`krateo.io/management-policy`) or deletion policy; per the upstream table an invalid
  management policy makes the CR observe-only. Correct the policy on the CR. Not measured on a CR.
  (On a RestDefinition the first reads `Synced=False/ManagementPolicyInvalid`; this chart's
  RestDefinitions carry no annotations, and all 25 were `Ready=True` and `Synced=True` on 0.96.0.)

### Other condition types

**New at 1.11.0 (read from the source; the live regression added what is said under
`UpdateBodyComplete`):** none of the following is a `Ready` reason, so `Ready=False` queries (A4, A5)
cannot see them and no alert is derived from them.

- **`Synced/CreateFailed`** (`ready-reasons.json:116`, `clearsBy: undetermined`, routes `outside` and
  `spec`): the `Synced` copy of `Ready/CreateFailed`, written by the same call. Same remedy as
  `CreateFailed` below: not measured.
- **`UpdateBodyComplete`** is a new condition **type** (`condition.go:660-663` at the tag; four rows,
  `ready-reasons.json:139-170`), written after an update when the controller prunes the request body
  to the update schema. It is on its own type on purpose, so a prune is not read as a `Ready` fault
  (`ready-reasons.md:214`). Its reasons:
  - `UpdateBodyComplete` (`True`): 0 of N request-body paths were pruned. Healthy.
  - `UpdateBodyPathsPruned` (`False`, `clearsBy: spec`): paths were dropped and not sent, and are
    named in the message (at most 20 listed). Intended if the omission is deliberate; otherwise the
    message's own remedies are an `inBody` field mapping, listing the field in the update schema, or
    `spec.resource.pruneUpdateBody=false`. In the live regression no sampled CR carried it (see the
    end of this list), so no kind of this chart was seen to produce it.
  - `UpdateBodyPruneDisabled` (`Unknown`, `clearsBy: spec`): `spec.resource.pruneUpdateBody=false`, so
    the whole body was sent unchecked. Not measured.
  - `UpdateBodyNothingInspected` (`Unknown`, `clearsBy: spec`): the prune ran and examined no path.
    Not measured.

  To list CRs whose body was pruned: `kubectl get <kind> -A -o json | jq -r '.items[] | select(any(.status.conditions[]?; .type=="UpdateBodyComplete" and .status=="False")) | [.metadata.namespace,.metadata.name] | @tsv'`
  (syntax-checked only; not run on a cluster).

  Measured in the live regression (status samples, converged and unconverged CRs, 83 samples carried
  the condition): `UpdateBodyComplete` was seen with `status=True`, reason `UpdateBodyComplete`, on
  15 of the 25 kinds (`CheckApproval`, `CheckExclusiveLock`, `CheckRequiredTemplate`, `CheckTask`,
  `Environment`, `Feed`, `FeedPermission`, `GitRepository`, `Group`, `PipelinePermission`,
  `RepositoryPermission`, `ServiceEndpointGitHubToken`, `ServiceEndpointServicePrincipal`,
  `ServiceEndpointToken`, `ServiceEndpointUsernamePassword`). No sample carried `UpdateBodyPathsPruned`,
  `UpdateBodyPruneDisabled` or `UpdateBodyNothingInspected`, and there were 0 `UpdateBodyPruned` or
  `UpdateBodyObjectEmptied` Events and 0 controller log lines naming them. The other 10 kinds were not
  seen carrying it in those samples; that is not evidence that they never write it.

**New at 1.16.0 (1.16.0 source, not measured):** two more conditions off `Ready`, so A4 and A5 cannot
see them.

- **`RequestBodyAddressable`** / `SpecFieldNotSendable` (`ready-reasons.json:188`, `clearsBy: spec`,
  `docs/log.md` issue 1213): names the top-level spec fields an update body has no destination for
  and the number of paths inspected (field names only, never values). It is a steady state, not a fault
  to retry.
- **`UpdateBodyComplete`** gains `UpdateBodyFieldsUnsendable` (`ready-reasons.json:180`, `False`,
  `clearsBy: spec`): the same defect seen from the prune report, so a resource with an unsendable field
  no longer reads `UpdateBodyComplete=True` beside it (`docs/log.md`, 1.16.0). The three other
  `UpdateBodyComplete` reasons above are unchanged. To list CRs with the new condition, adapt the
  `UpdateBodyComplete` query above to `.type=="RequestBodyAddressable"` (syntax-checked only; not run).
  Which kinds write `RequestBodyAddressable` was not recorded by the 1.16.0 live regression, so it stays unmeasured.

`Observed` (`ResponseObtained` or `NoResponseBody`) and `ResolverDigestRecorded` (`DigestRecorded` or
`DigestFieldAbsent`) are the controller's own and do not affect `Ready`. A parent that reads only
`Ready` and `Synced` does not see them. No alert is derived from them; the soak did not read them.

From oasgen-provider 1.22.0 `ResolverDigestRecorded` has two more reasons (source-read):

- `AdoptedWithoutComparison` (`True`): not a fault. The current Secret values became the baseline without being sent,
  and the reason stays after later pushes.
- `DigestKeyUnavailable` (`False`): a changed Secret value is **not** detected. Check that the Secret named in the
  message (`<restdefinition>-controller-digest-key`) exists and that the controller may `get` it. The reason clears by
  itself once the key is readable. No Event is written for it.

See [Secret rotation detection from oasgen-provider 1.22.0](usage.md#secret-rotation-detection-from-oasgen-provider-1220).

## What to do first, in any case

1. Run the quick-triage query and read the reason of every CR it prints.
2. Read `Synced`'s message on the same CR, then the controller log
   (`deploy/ado-<kind>-controller`) around the CR's name.
3. **Do not delete a CR to clear a condition.** For a kind that can leave an object behind in Azure
   DevOps, a plain delete releases the CR and keeps the object.
4. If a controller restarted (A1), capture the previous container's state and log before doing
   anything else (see above).
