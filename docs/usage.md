---
type: Usage
title: azuredevops-provider-kog — usage
description: How to install azuredevops-provider-kog on a cluster running oasgen-provider 1.26.2, provide the Azure DevOps PAT or a Microsoft Entra token, know what the controller logs unredacted, and migrate from the unmigrated classic provider or legacy KOG chart.
resource: oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog
tags: [krateo, kog, usage, install, migration]
timestamp: 2026-11-07T00:00:00Z
---

# Usage

## Prerequisites

- Kubernetes **>= 1.36** (required by the oasgen-provider 1.26.2 chart).
- oasgen-provider **1.21.0** or later. Chart 0.39.1 pins 1.26.2; the floor is `>= 1.21.0` (chart 0.32.0 is the last one with the floor `>= 1.16.0`). Install the `oasgen-provider-crds` chart, then `oasgen-provider`, then this chart. Before upgrading, read [Upgrading oasgen-provider to 1.26.2](#upgrading-oasgen-provider-to-1262), and the sections of the versions you skip.
  [examples/dev-cluster](../examples/dev-cluster/README.md) has the commands.
- An organization on Azure DevOps Services, the cloud service (`dev.azure.com`). Self-hosted Azure DevOps Server is
  not supported.
- An Azure DevOps PAT in a Secret. The PAT goes in the Configuration's basic-auth `password`. Or, from chart 0.37.0, a
  Microsoft Entra access token: [Signing in without a PAT](#signing-in-without-a-pat).

## Install

```sh
helm install ado oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog \
  --version 0.39.1 --namespace krateo-system
```

`ado` is the release name. Keep it short: with oasgen-provider 1.22.0 to 1.25.0, except 1.24.2, a name over 20 characters
leaves kinds not Ready ([the limit](../chart/README.md#keep-the-name-short)). Keep the name of an existing installation.

Both charts are also in the krateo-blueprints helm index (`operators` channel), with the same bytes.
Each RestDefinition must report `READY=True` before its kind is served:

```sh
kubectl get restdefinitions -n krateo-system -o wide
```

Generation warnings appear on each RestDefinition as `status.schemaWarnings` (and in the
oasgen-provider log as `Schema generation warning`). The field is omitted when a render produced
none, so read it together with `status.generatorBuild`: a build at the expected version plus no
`schemaWarnings` means "rendered, no warnings". The 1.6.0, 1.8.1, 1.8.2 and 1.8.3 renders all print 53 warnings
(identical sets), expected and harmless. Most say a path or query parameter "is omitted from the
generated spec because verb get supplies it" (oasgen-provider#497 tracks the "generation error:"
wording). The others are the findby "can never match" false positive (oasgen-provider#483) on 6
kinds (`CheckApproval`, `CheckExclusiveLock`, `CheckRequiredTemplate`, `Feed`, `Group`, `Pipeline`),
5 of which adopt live (run 108); `CheckRequiredTemplate` adoption is UNMEASURED. The 1.11.0 static
render prints 62 warnings, the same set as 1.10.0 (see
[Upgrading oasgen-provider to 1.11.0](#upgrading-oasgen-provider-to-1110)). The 1.16.0 render of
chart 0.28.0 prints 64 (see [Upgrading oasgen-provider to 1.16.0](#upgrading-oasgen-provider-to-1160)).

Then provide credentials and the Configurations:

```sh
kubectl -n krateo-system create secret generic azuredevops-pat \
  --from-literal=username=kog --from-literal=token="$AZURE_DEVOPS_PAT"
helm install ado-config \
  oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog-config \
  --version 0.39.1 --namespace krateo-system
```

Use a PAT scoped to one organization: global PATs stop working on 2027-01-27
([Microsoft, December 2026](https://devblogs.microsoft.com/devops/reduce-pat-usage-in-azure-devops-2026-refresh/)).

### Signing in without a PAT

From chart 0.37.0 the controllers can sign in with a Microsoft Entra access token of a service principal or managed
identity, sent as `Authorization: Bearer`. The default stays a PAT. Measured against Azure DevOps with `TeamProject` and
`GitRepository`; the results are in the [log](./log.md).

**The token lives about one hour, and nothing in this package renews it.** Something of yours must write a new token
into the Secret before the old one expires: [External Secrets](#renewing-the-token-with-external-secrets), or a scheduled
job that signs in as the identity. With an invalid token calls to Azure DevOps fail until a valid one is in the Secret.
The controller reads the Secret again on every pass, so a new token needs no restart. Measured: a repository that could
not be created with an invalid token was created 135 s after the valid one was put back, with no pod restarted. A failing
object is retried less and less often, so this can take longer.

What to create, after
[Microsoft's page](https://learn.microsoft.com/en-us/azure/devops/integrate/get-started/authentication/service-principal-managed-identity):

1. In the Microsoft Entra tenant your Azure DevOps organization is connected to: an app registration, which creates a
   service principal, or a managed identity for a workload that runs on Azure. For a service principal prefer a
   federated credential or a certificate over a client secret.
2. In Azure DevOps, **Organization settings > Users > Add users**: add the identity by its display name. Being in an
   Entra group is not enough. If you add it by id, use the **Object ID** under **Enterprise applications**, not the one
   under **App registrations**.
3. The access level **Basic** or higher if you manage repositories: **Stakeholder** does not include Azure Repos.
   Every organization where the identity has a paid level uses a license.
4. The projects, groups and permissions it needs, and no more. Entra application permissions have no effect here. With only
   the organization right **Create new projects** an identity can manage the projects it creates, with one exception
   measured: it is not an administrator of all environments there. So a `PipelinePermission` with
   `allPipelines: {authorized: true}` on an environment is refused (HTTP 401). Name the pipelines instead
   (`pipelines: [{id: 12, authorized: true}]`), or make it **Administrator** under **Pipelines > Environments > Security**.

Then a Secret with one key. `499b84ac-1321-427f-aa17-267ca6975798` is the Azure DevOps resource, the same for everybody
([Microsoft's page](https://learn.microsoft.com/en-us/azure/devops/cli/entra-tokens)). Signed in to the Azure CLI as the
identity (`az login --service-principal` or `az login --identity`):

```sh
kubectl -n krateo-system create secret generic azuredevops-entra \
  --from-literal=token="$(az account get-access-token \
    --resource 499b84ac-1321-427f-aa17-267ca6975798 --query accessToken -o tsv)" \
  --dry-run=client -o yaml | kubectl apply -f -
```

The same command renews the token. For a new installation, install the config chart with:

```sh
helm install ado-config \
  oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog-config \
  --version 0.39.1 --namespace krateo-system \
  --set authentication=bearer --set secretName=azuredevops-entra
```

`usernameKey` is not used. Through Krateo, set `authentication: bearer` and `secretName: azuredevops-entra` in the `spec`
of the config composition.

#### Renewing the token with External Secrets

[External Secrets](https://external-secrets.io) can fetch the token itself and renew it, with its
[Webhook generator](https://external-secrets.io/latest/api/generator/webhook/). Put your tenant id into `url`:

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: entra-login
  namespace: krateo-system
  labels:
    external-secrets.io/type: webhook   # without it the generator may not read this Secret
stringData:
  clientId: <client id of the app registration>
  clientSecret: <its client secret>
---
apiVersion: generators.external-secrets.io/v1alpha1
kind: Webhook
metadata:
  name: azuredevops-token
  namespace: krateo-system
spec:
  url: https://login.microsoftonline.com/<tenant id>/oauth2/v2.0/token
  method: POST
  headers:
    Content-Type: application/x-www-form-urlencoded
  body: >-
    grant_type=client_credentials&client_id={{ .entra.clientId }}&client_secret={{ .entra.clientSecret | urlquery }}&scope=499b84ac-1321-427f-aa17-267ca6975798%2F.default
  result:
    jsonPath: $
  secrets:
    - name: entra
      secretRef:
        name: entra-login
---
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  name: azuredevops-entra
  namespace: krateo-system
spec:
  refreshInterval: 20m
  target:
    name: azuredevops-entra
  dataFrom:
    - sourceRef:
        generatorRef:
          apiVersion: generators.external-secrets.io/v1alpha1
          kind: Webhook
          name: azuredevops-token
```

The token is in the key `access_token`, so install the config chart with `--set tokenKey=access_token` as well.

Measured with External Secrets 3.0.0 and a refresh every minute: tokens were fetched and renewed, and the controllers used
them. That test signed in with a signed assertion (`client_assertion`) instead of `client_secret`; the rest of the request
was the same. The client secret expires on the date you chose in Entra: replace it in `entra-login` before that. The
Webhook generator cannot sign assertions or use workload identity federation itself (source-read, 3.0.0).

#### Switching an existing installation

The order matters: the Configuration CRDs accept `bearer` only after the provider chart 0.37.0 is processed.

1. Upgrade the provider chart to 0.39.1 ([step 3 of the upgrade](#upgrading-oasgen-provider-to-1262)) and wait until every
   RestDefinition is `Ready`.
2. Check that every Configuration CRD has the new method, because `Ready` can still be the state from before the upgrade.
   This changes nothing, needs `jq`, and must run without an error and print nothing. If it lists a CRD, wait and repeat.
   Put your value if you changed `resourceGroup`:

   ```sh
   kubectl get crd -o json | jq -r '.items[]
     | select(.spec.group == "azuredevops.krateo.io" and (.spec.names.kind | endswith("Configuration")))
     | select(any(.spec.versions[]; .schema.openAPIV3Schema.properties.spec.properties.authentication.properties.bearer == null))
     | .metadata.name'
   ```

3. Create the Secret `azuredevops-entra` as above, and start what renews it.
4. Upgrade the config chart. Without `--reset-then-reuse-values` (helm 3.14 or later) helm drops the values you set before:

   ```sh
   helm upgrade ado-config oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog-config \
     --version 0.39.1 --namespace krateo-system --reset-then-reuse-values \
     --set authentication=bearer --set secretName=azuredevops-entra
   ```

   Through Krateo, change the version in its `CompositionDefinition`, then set the two values in the composition.

Keep the PAT Secret until your resources are `Ready` with the new sign-in. To go back, set `authentication=basic` and the
old `secretName`.

The identity is another user than the owner of the PAT: it needs its own rights on every project you manage, and Azure
DevOps records it as the author of what it changes.

### Using a Configuration from another namespace

A `configurationRef` may name a Configuration in another namespace. From oasgen-provider 1.26.0 the controllers can be
configured to ask, before reading it, whether the resource's namespace is permitted to `use` that Configuration, via a
SubjectAccessReview. **This is off by default** (`rdc.crossNamespaceConfigurationConsent: false`): a cluster that does
not switch it on makes no such check. A Configuration in the resource's own namespace never needs a grant.

When it is on, the Configuration's own namespace must grant the `use` verb on that Configuration to the consuming
namespace. The grant is per namespace, not per service account: every service account of the consuming namespace is
covered.

**Grant first, then switch on.** Without the grant, resources that worked before are refused too, and deleting one does
not finish until the grant is there.

1. In the Configuration's namespace, grant each consuming namespace the kinds it uses. The resource name is the kind in
   lower case plus `configurations`:

   ```yaml
   apiVersion: rbac.authorization.k8s.io/v1
   kind: Role
   metadata: {name: use-azuredevops-configurations, namespace: krateo-system}
   rules:
     - apiGroups: [azuredevops.krateo.io]
       resources: [environmentconfigurations, pipelineconfigurations]
       resourceNames: [azuredevops]
       verbs: [use]
   ---
   apiVersion: rbac.authorization.k8s.io/v1
   kind: RoleBinding
   metadata: {name: use-azuredevops-configurations-team-a, namespace: krateo-system}
   roleRef: {apiGroup: rbac.authorization.k8s.io, kind: Role, name: use-azuredevops-configurations}
   subjects:
     - {apiGroup: rbac.authorization.k8s.io, kind: Group, name: "system:serviceaccounts:team-a"}
   ```

2. Check each grant. It must print `yes`:

   ```sh
   kubectl auth can-i use environmentconfigurations.azuredevops.krateo.io/azuredevops -n krateo-system \
     --as-group=system:serviceaccounts:team-a --as=system:serviceaccount:team-a:default
   ```

3. Switch it on. This restarts every generated controller, also those of other providers in the cluster, and the check
   then applies to them too:

   ```sh
   helm upgrade oasgen-provider oci://ghcr.io/krateo-platformops/charts/oasgen-provider \
     --version 1.26.2 --namespace krateo-system --reset-then-reuse-values \
     --set rdc.crossNamespaceConfigurationConsent=true
   ```

A refused resource says `this resource may not use a configuration in that namespace`. The message does not say whether
the Configuration exists.

Measured with chart 0.39.0 on 1.26.2 (2027-01-01, kind, Kubernetes 1.36, a stand-in for Azure DevOps), one resource of
each of the 25 kinds in another namespace:

| Setting | Grant | Result |
|---|---|---|
| off (default) | none | none refused |
| on | none | all 25 refused; an `Environment` that worked before stayed in the stand-in, and its deletion did not finish |
| on | to the namespace | none refused, 41 seconds after the grant; the waiting `Environment` was created and the deletion finished by themselves |
| on | to another namespace, or for another Configuration name | refused |
| off again | none | works |

For the full explanation: `helm show values oci://ghcr.io/krateo-platformops/charts/oasgen-provider --version 1.26.2` and
[oasgen-provider#1371](https://github.com/krateo-platformops/oasgen-provider/issues/1371).

### Running it in production

[runbook](./runbook.md) has the alerts, with thresholds taken from the 61.8 h soak, and a step for
every `Ready` reason. This page keeps the measured behaviour it links to.

### What the controller logs

Request bodies are redacted: a value a `secretRef` resolves (the ServiceEndpoint kinds' secret
parameter) never appears in a logged request, and the PAT or Entra token travels in the `Authorization` header,
which is redacted by name. Since oasgen-provider 0.57.0 (oasgen-provider#570), the two paths that
were not redacted are: the error-body snippet every failed call logs at INFO (#567), and the
response bodies `krateo.io/connector-verbose: "true"` dumps (#566). This chart did not measure
that redaction itself (it needs a failed call that echoes a secret); the source is the upstream
change and its tests. Clusters still on 0.56.0 or earlier log both unredacted. Since 1.26.2 a secret value is also
hidden where it appears JSON-escaped or URL-escaped (source-read).

Keep `connector-verbose` off outside debugging regardless, and give read access to the controller
logs only to those who may read the Secrets.

### Resource requests and limits for the controllers

The generated controllers run **BestEffort** by default: `rdc.resources` is `{}` in the
oasgen-provider chart (checked at 1.8.3), so the pods have no requests or limits. The value is
**chart-wide**: oasgen-provider renders one `resources:` block into every generated controller
Deployment, so one setting applies to all kinds. Per-kind limits are tracked upstream in
[oasgen-provider#1096](https://github.com/krateo-platformops/oasgen-provider/issues/1096).

Measured on oasgen-provider 1.8.3 with 19 of this chart's 25 controller kinds (28 CRs, 1 to 3 per kind,
`resyncInterval` 180 s) over a clean 61.8 h window: 472 spec edits, 10 controller rollouts and 1
node drain. Readings are `kubectl top` every ~300 s (748 ticks). Max and p99 are over every reading
of every pod of that kind (11 to 12 pod lives per kind). The soak did not deploy 6 kinds, so they are
unmeasured: `CheckApproval`, `CheckRequiredTemplate`, `PullRequest`, `Queue`, `Run` and
`ServiceEndpointServicePrincipal`. The recommendation below is an extrapolation for them:

| Pod | Memory max (MiB) | Memory p99 (MiB) | CPU max (m) | CPU p99 (m) |
|---|---|---|---|---|
| Highest controller kind per column | 21 | 21 | 18 | 11 |
| Lowest controller kind per column | 15 | 14 | 5 | 4 |
| All 19 measured controller kinds pooled | 21 | 20 | 18 | 8 |
| oasgen-provider itself | 47 | 47 | 53 | 38 |

Memory did not grow: the median slope per kind was 0.000 MiB/h, and no container was OOMKilled.

These measurements are from oasgen-provider 1.8.3; they have not been repeated on 1.11.0. The 1.11.0
regression (a live regression on a kind cluster, Kubernetes 1.36, 2026-12-17) was functional, not a
soak, and took no memory or CPU readings, so these figures and the recommendation below stay as
measured on 1.8.3.

**Recommended `rdc.resources`:**

| Field | Value | Derivation |
|---|---|---|
| `requests.memory` | `24Mi` | The highest per-kind p99 (21 MiB), rounded up to a multiple of 8. |
| `limits.memory` | `96Mi` | 4 times the highest measured max (21 MiB), rounded up to a multiple of 32. Memory is not compressible, so crossing the limit kills the pod. The 4x margin is a judgement, not a measurement: it covers the sampling gap, larger responses and more CRs than were tested. |
| `requests.cpu` | `20m` | About twice the highest per-kind p99 (11 m), and above the highest measured max (18 m). |
| `limits.cpu` | none | The controllers are bursty and idle in between (p99 at most 11 m). A CPU limit throttles bursts, which slows reconciles and rollouts, and protects nothing here: an unlimited pod can only use what the node has free. |

Set it on the oasgen-provider chart, not on this one:

```yaml
# values.yaml for the oasgen-provider chart
rdc:
  resources:
    requests:
      cpu: 20m
      memory: 24Mi
    limits:
      memory: 96Mi
```

```sh
helm upgrade oasgen-provider oci://ghcr.io/krateo-platformops/charts/oasgen-provider \
  --version 1.26.2 --namespace krateo-system -f values.yaml
```

Use the version you run. With `-f` or `--set`, helm drops the values you set earlier and do not pass again; add
`--reset-then-reuse-values` (helm 3.14 or later) to keep them. Changing `rdc.resources` changes the controller Deployments, so expect every generated controller to roll
once. That rollout was **not measured** for this setting, and neither was running the controllers
with these values: the soak ran them BestEffort.

**What the measurements do not cover:**

- **Sampling.** Ticks are about 300 s apart, so a spike shorter than that is invisible. The max of
  the samples is a lower bound on the true peak, which is one reason the limit is a multiple of it.
  `kubectl top` also reports whole MiB and whole millicores.
- **Larger CR counts.** Each kind had 1 to 3 CRs. Memory per CR was not measured, so a kind with
  hundreds of CRs may need more than 96Mi. Raise the limit before you scale a kind up.
- **Vendor slowness.** The soak ran against a responsive Azure DevOps. Slow or large responses
  were not exercised.
- **Startup bursts shorter than 300 s.** A controller's first minutes after a rollout are covered
  only by whatever ticks fell in them.
- **oasgen-provider after 1.8.3.** Nothing here was measured on a later version, and a new
  rest-dynamic-controller image can change the footprint.
- **oasgen-provider itself.** Its numbers are in the table for reference only. `rdc.resources`
  does not apply to it; it has its own top-level `resources` value, left unset here.

### One installation per kind and cluster

From chart 0.34.0 the chart refuses to install a kind that another live installation in the cluster already owns, before
anything is created. Use the existing installation and delete the new one, or give the new one other `kinds`: two
installations with no kind in common are allowed, and so is another `resourceGroup`. The owner of a kind is written in
the annotation `krateo.io/owned-by-restdefinition` of its CustomResourceDefinition, as `<namespace>/<release>-<kind>`.

Through Krateo the refusal is on the second composition: `ChartRenderable` is `False` with reason `TemplateRefused`. Since
core-provider 2.13.196 its message names only the place in the chart:

```text
The blueprint refused these values, in azuredevops-provider-kog/templates/once.yaml:24; its own text is not shown here
```

To show the chart's explanation there, the platform team adds the chart to core-provider's values. The text is the same
in every version from 0.34.0 to 0.39.1 and contains no value:

```yaml
errorTexts:
  additionalCheckedCharts:
    - oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog >=0.34.0 <=0.39.1
```

The address must be the one in the CompositionDefinition's `spec.chart.url`; with a mirror written there, list the
mirror. Plain `helm install` always shows the explanation. Measured with chart
0.39.0 on core-provider 2.13.206: both messages appeared 10 seconds after the second composition was created, no
RestDefinition was created, and the first installation kept all its objects.

The check reads that CustomResourceDefinition and, if it names another owner, lists the RestDefinitions, so whoever
installs needs `get` on CustomResourceDefinitions and `list` on RestDefinitions across the cluster. Without them, set
`checkExistingInstallation: false`, on install and on every upgrade; oasgen-provider then still refuses a second owner
itself. `helm template` sees no cluster and checks nothing. Under Krateo the lookups work, with no "forbidden" in the
logs (measured on chart 0.34.0 with core-provider 2.13.193): chart-inspector renders with read access to every resource
and derives the composition controller's rights from what the render read. The load was measured on chart 0.34.0 with
core-provider 2.13.193, on one idle installation, in one window of 10 minutes each: chart-inspector logged 30 lines
about the composition with the check, and 20 with `checkExistingInstallation: false`. The explanation is source-read:
because the chart calls `lookup`, the composition controller asks chart-inspector on every pass instead of reusing the
rights it derived before.

**Known issue on oasgen-provider 1.22.0 and older** (measured with chart 0.33.1, through Krateo): a second copy that got
past the chart is refused only by oasgen-provider, kind by kind
([oasgen-provider#1383](https://github.com/krateo-platformops/oasgen-provider/issues/1383)), and deleting it leaves its
25 RestDefinitions in deletion (still there after 15 minutes on 1.21.0 and 6 minutes on 1.22.0). Restarting
oasgen-provider does not free them (measured after the update to 1.22.0, 5 minutes).

A copy in a namespace that **sorts before** the first installation's does more harm on 1.22.0 and older: the controllers
of the first installation read the copy's RestDefinition, not their own (source-read: the first RestDefinition of the
kind in namespace and name order). Measured on 1.22.0: once the copy's OpenAPI ConfigMap was gone, deleting an
`Environment` of the first installation did not finish (3 of 3 still there after 300 seconds); in the same state on
1.24.0 it finished in 3 and 4 seconds. With the copy in a namespace that sorts **after** the first's, in the same state
on 1.22.0, deleting an `Environment`, a `Queue` and a `Feed` of the first installation finished in 3 seconds, so the
namespace order decides this.

Update to oasgen-provider 1.26.2 (1.24.2 is fine too). Measured on 1.24.0, with the stuck copy in the first installation's namespace, in one sorting
before it and in one sorting after it: the stuck RestDefinitions were gone within 21 seconds without help; no RBAC
object, CRD or other object of the first installation was deleted or replaced.

### Known issue: a create interrupted by a network error can leave a CR stuck

**Affects chart 0.12.0 and later** (oasgen-provider 0.76.0 onward; the code involved is present
from at least 0.70.0), on the 15 kinds with a `findby`: `CheckApproval`, `CheckExclusiveLock`,
`CheckRequiredTemplate`, `Environment`, `Feed`, `GitRepository`, `Group`, `Pipeline`, `PullRequest`,
`Queue`, the four `ServiceEndpoint*` kinds and `TeamProject`. Reported upstream as
oasgen-provider#901; not fixed in any release yet (present in 0.96.0, measured; still open in
oasgen-provider 1.4.0, see "Where it stands upstream" below).

When a create request fails at the network level, with no HTTP status (for example `connection
reset by peer`), the controller cannot tell whether Azure DevOps made the object. Before trying
again it looks the object up with the kind's `findby`. If that list matches nothing, the
controller does not take it as proof that the object is absent, because a mismatch can have other
causes. So it neither creates again nor clears the state: the CR waits indefinitely, and a delete
waits with it.

- **Measured on oasgen-provider 0.90.0** (2026-11-22, one controller pod, no restart): a
  `GitRepository` whose create Azure DevOps kept refusing with 400. One retry's request was
  reset (`read: connection reset by peer`); 2.5 minutes later the CR read
  `Ready=False/CreateOutcomeUnknown` and stayed there.
- **Measured on 0.89.0** (2026-11-22): the same state, in a run where the controller was
  restarted twice while the create was being retried (what interrupted the request was not
  captured). A plain `kubectl delete` did not complete within 180 seconds.
- **The state survives controller restarts** (three controller pods on 0.90.0), and a plain
  `kubectl delete` does not complete (180 seconds on 0.89.0; on 0.90.0 the CR was still present
  almost 7 minutes after the delete was requested, when the annotation was removed).
- **Measured on 0.91.1** (2026-11-24, one controller pod, no restart): a new `GitRepository` whose
  create Azure DevOps refused with 400. Its third attempt, 3.6 seconds after the first, was reset
  (`read: connection reset by peer`). The CR read `Ready=False/CreateOutcomeUnknown` 5 seconds
  later and stayed there for the 12 minutes it was watched. A plain `kubectl delete` had not
  completed after 120 seconds.
- **No Warning event is emitted for this state.** A CR stuck at `CreateOutcomeUnknown` has no
  event in `kubectl get events`: the API server refuses the event because its message exceeds the
  1024-character limit (oasgen-provider#967). Recognise the state from the `Ready` condition
  (`Ready=False`, reason `CreateOutcomeUnknown`), not from events, and do not alert on an event.
  oasgen-provider 1.1.0 shortens the existence-check message (#967, still open on 2026-11-30); this
  chart has not yet measured a stuck CR of a kind with a `findby` on 1.1.0 or 1.3.0.
- **Measured on 0.96.0** (2026-11-25, one controller pod, no restart): the same refused
  `GitRepository`, 33 minutes after its first refusal, had one retry reset (`read: connection reset
  by peer`) and has read `Ready=False/CreateOutcomeUnknown` since, with its `lastTransitionTime`
  unchanged.
- **How often:** in the failed `GitRepository` creates logged in these runs, 1 of 303 was a reset
  on 0.90.0, 1 of 548 on 0.91.1, 0 of 444 on 0.94.0 and 1 of 71 on 0.96.0 (the retries stop once
  the CR is stuck). Three resets are too few for a rate.
- **Not measured:** a create Azure DevOps would accept, interrupted naturally. A CR put into that
  state by hand (below) behaves the same way.

**Where it stands upstream (oasgen-provider 1.4.0):** the issue is still open.

- oasgen-provider#901 was open on 2026-11-30 (checked on GitHub). Earlier text said its fix was held
  on unstructured-runtime#137; that issue is now closed. This chart has not measured whether 1.3.0
  changes the stuck state.
- unstructured-runtime#140 (a clearer report on the CR for this state) was open on 2026-11-30.
  oasgen-provider 1.4.0 already changes what the CR shows in this state. Measured on 1.4.0 with a
  `GitRepository` stranded at `CreateOutcomeUnknown` by a case-variant name, not by a network error
  (runs s140a and s140d): after the 15m bound it moves to `Ready=False/CreateOutcomeUnresolved` with
  a Warning event; a delete shows `Ready=False/DeletionWaitsOnCreateOutcome` and waits with no time
  bound; removing `krateo.io/external-create-pending` while it is deleting releases it in 1 s. The
  network-error path itself was not re-measured on 1.4.0. For a case-variant name on `GitRepository`,
  `Environment` and `Feed`, chart 0.23.0 no longer strands the CR: it adopts the object (see
  [caseFold](#fixed-in-0230-casefold-adopts-a-case-variant-name)).
- `GitRepository` cannot use oasgen's opt-in `absenceIsAuthoritative` (#987), because Azure DevOps lets a repository
  be renamed and the lookup matches on `name`.

**How to recognise it:** `Ready=False` with reason `CreateOutcomeUnknown`, and a message that
contains `findby listed successfully but no item matched`. The CR's
`krateo.io/external-create-pending` annotation holds a later time than its
`krateo.io/external-create-failed` annotation, if that one is present.

**What to do:** look for the object in Azure DevOps, by the fields the kind identifies it with
(the repository name for `GitRepository`, for example).

- **The object does not exist:** remove the annotation, so the controller creates it again:
  `kubectl annotate <kind> <name> krateo.io/external-create-pending-`. Measured on 0.90.0 on a
  `GitRepository` put into this state by hand (the annotation set and no create recorded, the
  marker state of a create that never reached Azure DevOps): the repository was created and the CR
  was `Ready=True` 12 seconds after the annotation was removed, with exactly one repository in Azure
  DevOps. On 0.91.1 the same test took 22 seconds, with the same result.
- **The CR is being deleted:** a plain delete does not complete on its own. Removing the
  annotation released it in about one second, measured on the naturally stuck CRs above (0.90.0 and
  0.91.1), and in 3 seconds on 0.91.1 on a CR put into this state by hand, with a repository name
  Azure DevOps accepts, whose plain delete had not completed after 240 seconds.
  The controller logged `External resource is not addressable, releasing finalizer without calling
  the API`: it sent no create, and no delete either. **So if the interrupted create did reach Azure
  DevOps, the object stays there:** look for it, and delete it yourself if you do not want it. With
  the accepted name, nothing was created by the release: the repository was neither in the live
  list nor in the recycle bin, right after it and 3 minutes later.
- **The object exists:** do not remove the annotation, because that sends the create again. The
  list did not match an object that exists, so compare the CR's identifying fields with the
  object's and report the mismatch.

### Known issue: chart 0.3.0–0.12.0 can delete a different check

Chart versions 0.3.0 through 0.12.0 pin oasgen-provider 0.62.0–0.76.0. Every oasgen-provider from
0.62.0 through 0.82.0 has delete-path identifier recovery without the ambiguous-match refusal
(oasgen-provider#994; the refusal landed in 0.83.0, first installable in 0.83.1). With those
versions, a `CheckApproval` or `CheckRequiredTemplate` CR deleted right after it is applied, while
Azure DevOps holds another check with the same type and resource, can delete that other check. No
occurrence is known. Upgrade the chart to 0.13.0 or later.

### Fixed in 0.23.0: caseFold (a GitRepository name that differs only in case)

Up to chart 0.22.0, a `GitRepository` CR whose `spec.name` differed only in letter case from an
existing repository did not adopt it: the create was refused with HTTP 409
`GitRepositoryNameAlreadyExistsException` and the CR stayed at `Ready=False/CreateOutcomeUnknown`
(oasgen-provider#1007). Chart 0.23.0 sets `identifierComparison: caseFold` on the `findby` verb of
`GitRepository`, `Environment` and `Feed`, so the CR adopts the existing object. See
[Fixed in 0.23.0: caseFold adopts a case-variant name](#fixed-in-0230-casefold-adopts-a-case-variant-name),
which also says what the fold does not do: it postpones a rename, it does not prevent it.

The older measurements of the stranded state (oasgen-provider 1.1.0, chart 0.19.0 and 0.20.0, and
the 1.4.0 escalation runs) are kept in [log](./log.md).

### Fixed in 0.23.0: caseFold adopts a case-variant name

Azure DevOps treats the names of repositories, environments and feeds without regard to letter
case, and oasgen-provider's `findby` compared them exactly, so a CR whose `spec.name` differed only
in case from an existing object was not matched, a create was refused, and the CR was stranded at
`CreateOutcomeUnknown`. Chart 0.23.0 sets `identifierComparison: caseFold` on the `findby` verb of
`GitRepository`, `Environment` and `Feed` (read back from the live RestDefinitions: exactly those 3).
The field needs oasgen-provider 1.6.0, the version this chart pins; it was not measured on an older
oasgen-provider.

Measured on `GitRepository`, `Environment` and `Feed` (runs cf1 on oasgen-provider 1.5.2 and cf2 on
1.6.0; every verdict as registered on 1.6.0, disposable GKE clusters, 2026-11-30/12-01):

- **Adopt instead of strand.** A CR whose `spec.name` differs only in case from an existing object
  adopts it: `status.id` equals the object's id, `Ready=True`, 0 creates. This took 1 to 6 s. Over 2
  resyncs there were 0 updates and the vendor kept its own spelling. Without `caseFold` (before this
  release), the same CR stranded at `CreateOutcomeUnknown`.
- **Near-miss.** A name that differs by more than case is NOT adopted.

**The rename.** Adoption alone keeps the vendor's spelling. These kinds send `name` in every update
body (the `compareScope` of their update verb includes it), so:

- the FIRST update of ANY field renames the vendor object to the CR's spelling (measured on
  `Environment` and `Feed` with a description change);
- a case-only edit of `spec.name` renames it at once (measured on `GitRepository`).

**The fold postpones the rename; it does not prevent it.** If the vendor's spelling matters, set
`spec.name` to it exactly before you change anything else on the CR.

After such an update, `Ready` shows `Updating` until the next resync (about 2 to 2.5 min measured).
That is a known upstream gap (oasgen-provider#648 / unstructured-runtime#155), not `caseFold`.

Not measured: kinds other than these three (none of them has `caseFold`).

### Fixed in 0.23.0: a Feed re-applied while its name is reserved completes by itself

Deleting a `Feed` CR deletes the feed in Azure DevOps. The feed goes to Azure DevOps' feed recycle
bin, and the controller does not purge it. While the feed is in the recycle bin, Azure DevOps
reserves its name and refuses a create with HTTP 409 `FeedNotReleasedException`. Up to chart 0.22.0
the re-applied CR stayed at `CreateOutcomeUnknown` even after the old feed was purged (measured on
1.3.0, see [log](./log.md); oasgen-provider#1013). Chart 0.23.0 sets `conflictNotCreated` on the
`Feed` create verb, so that 409 is read as "not created":

```yaml
conflictNotCreated:
  - path: .typeKey
    equals: [FeedNotReleasedException]
```

Measured on oasgen-provider 1.6.0 (run fr4, the field patched live), re-applying a `Feed` whose name
is still reserved because the old feed is in the recycle bin:

- `Ready=False/Creating` and `Synced=False/ReconcileError` at +7 s; never `CreateOutcomeUnknown`
  (85 samples). 0 extra feeds.
- The controller logs `vendorResponse` (verb `create`) with the `FeedNotReleasedException` body on
  each refused attempt: `kubectl -n <ns> logs deploy/ado-feed-controller | grep vendorResponse`.
- After the old feed was purged from the recycle bin, the CR reached `Ready=True` with the new feed's
  id in 128 s, with no manual step.
- **No `CreateRefusedPersistently` within the hold.** It reports after 1 h; not observed.

**The remaining step.** The name stays reserved until the old feed is purged from the recycle bin
or Azure DevOps releases it on its own. Purge it (measured through the REST API: `DELETE
https://feeds.dev.azure.com/{organization}/{project}/_apis/packaging/feedrecyclebin/{feedId}?api-version=7.1`;
the purge released the name within 1 s) or wait. The CR then completes by itself. How long Azure
DevOps keeps a deleted feed was not measured.

**Retry cadence while the name is reserved.** On EVERY resync the controller sends a burst of 6
POSTs (backoff about 1, 2, 4, 8 and 16 s), so about 6 per 180 s resync per CR: 24 POSTs in about 7
minutes. Each is refused; none creates anything. This continues for as long as the name stays
reserved (about 2 per minute per CR). Tracked upstream as
[oasgen-provider#768](https://github.com/krateo-platformops/oasgen-provider/issues/768), which
measured the same shape against a 422; not fixed in this release. According to the maintainers'
reading of the runtime, the retry budget is per queued event and every resync queues a new one.

**The field needs oasgen-provider >= 1.6.0.** Older generated CRDs silently drop `conflictNotCreated`
from the RestDefinition, so on an older oasgen-provider the CR stays at `CreateOutcomeUnknown` as
before.

**What it does not match.** Azure DevOps answers a case variant of a LIVE feed's name with HTTP 409
`FeedNameAlreadyExistsException`, which is not matched. With `caseFold` (above) such a CR adopts the
live feed. In run fr4 `caseFold` was off, and that control CR stayed at `CreateOutcomeUnknown`. A
case variant of a name in the recycle bin gets `FeedNotReleasedException`, so it is handled like the
exact name.

Vendor facts (run f409a): the 409 body is JSON, 379 bytes, with a top-level `typeKey`. `errorCode` is
0 in every response, so it cannot be used as an identifier. The body was identical under six
`Accept-Language` values.

### Known issue: unstructured-runtime#149, drift found when a CR is adopted or recovered is applied on the next resync

When a CR is adopted or recovered and the pass that does it is dispatched as Observe, drift found in
that pass is not followed by an immediate Update. The change is applied on the next resync, so the
delay is bounded by one `resyncInterval` (180 s by default). It is a latency defect, not a strand:
the change is applied, later.

- **Measured:** 103.2 s in one run (run s140c: an `Environment` adopted on oasgen-provider 1.4.0; the Update came on the next resync, identified by its work item's `queuedAt`).
  Other runs and kinds: not measured.
- **Upstream:** unstructured-runtime#149, open, with no fix in progress.
  <https://github.com/krateo-platformops/unstructured-runtime/issues/149>

### Known issue: a Queue created by pool name does not work today (oasgen-provider#508)

**Point 1 was measured on oasgen-provider 1.16.0 (disposable GKE cluster, 2026-12-19). Points 2 and 3
are a static reading of the `Queue` RestDefinition and of the oasgen-provider 1.16.0 source and
`docs/log.md`.** It applies to `Queue` only: it is the one kind in this chart that declares a `dependentLookup` (`poolId`,
which turns `spec.pool.name` into a pool id).

**1. A pool name does not work today (oasgen-provider#508, open).** A dependent lookup cannot send a
static query parameter, and the pools endpoint requires `api-version`, so on 1.16.0 the `poolId` lookup
request fails (measured; `missing query parameter: api-version`; `restclient.go:255` and `:890` at
tag 1.16.0 still validate every call, and `lookup_runner.go` builds the lookup's query only from the
lookup's own parameters). The create path at `restResources.go:2080` branches only on the typed
referent-missing error, which `lookup_runner.go:366` constructs only when a lookup found no matching
item. Any other lookup error, this one included, returns as an ordinary create error. Measured: the final conditions were `Ready=False`/`Creating` and `Synced=False`/`ReconcileError`,
with the message `create failed: running dependent lookups: dependent lookup "poolId" (GET
/{organization}/_apis/distributedtask/pools): missing query parameter: api-version`. The
`krateo.io/external-create-failed` annotation was set, and `krateo.io/external-create-not-requested` was
never set (18 of 18 samples over 5 minutes), so the stall described under 2 is not armed. No queue was
created at Azure DevOps and the CR never reported `Ready` or `Synced` True. The pool existed, and a control
`Queue` with `spec.pool.id` for the same pool reached `Ready=True` and was created. It fails loudly. See the
comment in `chart/templates/rd-queue.yaml`.

**2. A related stall (oasgen-provider#1302) is fixed in oasgen-provider 1.17.0, and is not expected to coexist with #508.**
Labels: *source-read* is a static reading of code or docs; *reasoned* is an inference. Nothing here was measured.
The 1.17.0 regression did not exercise the fix: no resource was in that state.

- *Source-read:* on 1.16.0 the #1302 stall exists for a kind whose `dependentLookup` is declared on
  `create` only, which is `Queue`'s `poolId` (oasgen-provider 1.16.0 `docs/log.md`, "Known issue: a
  resource whose dependency was created after it can stall, reporting "up to date" (issue 1302)").
  `spec.pool.name` cannot reach it on 1.16.0, because the lookup errors (point 1) before a create is
  declined for a missing referent.
- *Source-read:* the stall was fixed upstream after 1.16.0, in commit f441413 (oasgen-provider#1307), and is
  released in oasgen-provider 1.17.0 (its `docs/log.md` section for 1.17.0). A declined create is no longer
  reported as converged: Observe reports the queue absent and Create retries on its recheck timer instead
  of latching. The stall described here is therefore a 1.16.0 behaviour; it was not re-measured on 1.17.0.
- *Reasoned:* oasgen-provider tags are cut from `main` and there are no release branches, so the release
  that fixes #508 is expected to carry f441413 too. The exception is a maintenance release cut from an
  older tag. So the two are not expected to coexist in a release.
- *If you ever see it* (for example on a build that has the #508 fix but not f441413): `Ready=False` with
  reason `Pending`; the controller logs `External resource is up to date` indefinitely for a queue that
  was never created; `delete` wedges, reporting `DeletionWaitsOnCreateOutcome`; no error is logged. The two
  clearing routes, quoted verbatim from oasgen-provider 1.16.0 `docs/log.md`:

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

  For a `Queue`, confirm in the project's agent queues that none with that name exists before clearing
  either annotation.

**3. `spec.pool.id` avoids both.** A `Queue` that sets `spec.pool.id` never runs the lookup, because of
the guard `when: customResourceFieldAbsent spec.pool.id`. Use it.

- **Upstream:** oasgen-provider#508 (open, no milestone, no fix commits); oasgen-provider#1302, fixed by
  oasgen-provider#1307 (released in 1.17.0).
  <https://github.com/krateo-platformops/oasgen-provider/issues/508>

### Fixed in 0.98.0: a refused create is checked for an existing object before it is retried

Up to 0.97.0, in every oasgen-provider release its maintainers checked (0.80.0 to 0.96.0), a create
refused with 400, 401, 404 or 422 was retried within seconds without looking the object up first
(oasgen-provider#919). Only the three-minute resync looked. On 0.91.1, one refused `GitRepository`
sent 410 create requests in 3 h 18 min with 69 logged lookups that matched nothing; 341 requests
directly followed another with no such lookup between them. If something else created the object
meanwhile, the retry could create a second one where the API allows it. It did on Keycloak.

**From 0.98.0 (unstructured-runtime v1.34.0)** the controller runs an existence check before it
retries a refused create. For this chart's kinds with a `findby`, a listing that
finds no match is not treated as proof of absence: the check either adopts a match, or the create
is retried as before. Measured on 0.98.0 (2026-11-28) on a refused `GitRepository`: every retried
create was preceded by an existence check, and each check logged that absence cannot be confirmed
(a `findby` listing with no match is not proof of absence); none adopted, none found it definitely
absent. Nothing duplicates here, because Azure DevOps refuses a
second object for every such kind. Measured on 2026-11-24 by sending each kind's create twice to
Azure DevOps, with the same identifying fields:

| Second create | Kinds |
|---|---|
| Refused with 409 | `Environment`, `Feed`, `GitRepository`, `PullRequest`, `Queue`, the four `ServiceEndpoint*` |
| Refused with 400 | `CheckApproval`, `CheckExclusiveLock`, `CheckRequiredTemplate`, `Pipeline`, `TeamProject` |
| Accepted (201), returning the group that already exists | `Group`, in the same scope |

Each kind had exactly one matching object afterwards. Not measured: the two creates arriving at the
same moment, a `Group` without `spec.scopeDescriptor`, and the retry itself running into an object
made by another writer.

### Fixed in 0.96.0: one failed read no longer restarts the hour before `CreateRefusedPersistently`

`CreateRefusedPersistently` is reported once a refused create has gone an hour without the resource
becoming Ready. Up to 0.95.0 that hour was counted from `Ready`'s `lastTransitionTime`. A single
error while the controller reads the resource from Azure DevOps (a 503, for example) sets
`Ready=Unknown/ObserveFailed` for a moment, and when `Ready` returned to `False` its
`lastTransitionTime` was new, so the hour started again and the reason read `Creating` until it had
passed (oasgen-provider#929). The controller kept retrying throughout; only the report was delayed.

**From 0.96.0 the hour is counted from the annotation `krateo.io/create-refused-since`**, written at
the first refusal. A failed read still sets `Ready=Unknown/ObserveFailed` for a moment and still
gives `Ready` a new `lastTransitionTime`, so do not time the refusal from that field; the reason
comes back at the next write, and its message counts from the first refusal. Measured on 0.96.0
with the same fault as below: `CreateRefusedPersistently` "not Ready for 1m49s", then the failed
read, then 4 seconds later `CreateRefusedPersistently` "not Ready for 7m53s", with the annotation
unchanged. Upgrading to 0.96.0 restarts the reporting period once for a resource already refused
across the upgrade (it has no annotation yet; oasgen-provider's reading, not measured here).

Before 0.96.0, measured on 0.91.1 and 0.92.0 on 2026-11-25, with the hour shortened to 60 s
(`REST_CONTROLLER_CREATE_REFUSAL_REPORT_AFTER`). A `GitRepository` with a name Azure DevOps refuses
reached `CreateRefusedPersistently`. Its `GitRepositoryConfiguration`'s `findby` api-version was
then set, until the next read, to a value Azure DevOps answers with 400, and restored. Every write
to the CR was recorded, and both versions gave the same sequence:

| | `Ready` | `lastTransitionTime` |
|---|---|---|
| Before the fault | `False/CreateRefusedPersistently` | unchanged over 240 s |
| The failed read | `Unknown/ObserveFailed` | new |
| Next write | `False/Creating` | new again |
| One resync later | `False/CreateRefusedPersistently` | the one from `Creating` |

The same thing happened unprovoked on 0.92.0 and on 0.93.0, during regression runs: one 503 from
Azure DevOps took a CR from `CreateRefusedPersistently` back to `Creating` with a new
`lastTransitionTime`. "Cannot observe external resource" in the controller log shows when a read
failed.

### Kinds that can leave an object behind in Azure DevOps

Six kinds can end up with an object in Azure DevOps that no custom resource (CR) points to. Each one
has a single way to look its object up, a `get` addressed by a status field that only the create
response fills in:

| Kind | `get` addressed by | Create | Azure DevOps list endpoint (all `api-version=7.1`, except the checks list, `7.1-preview.1`) |
|---|---|---|---|
| `CheckTask` | `status.id` | `POST pipelines/checks/configurations` | `GET pipelines/checks/configurations?resourceType=&resourceId=` |
| `GitPush` | `status.pushId` | `POST git/repositories/{repositoryId}/pushes` | `GET git/repositories/{repositoryId}/pushes` |
| `PolicyBuildValidation` | `status.id` | `POST policy/configurations` | `GET policy/configurations` (filters: `scope`, `policyType`) |
| `PolicyRequiredReviewers` | `status.id` | `POST policy/configurations` | same |
| `PolicyStatus` | `status.id` | `POST policy/configurations` | same |
| `Run` | `status.id` | `POST pipelines/{pipelineId}/runs` | `GET pipelines/{pipelineId}/runs` |

All paths sit under `https://dev.azure.com/{organization}/{project}/_apis/`. The list endpoints are
read from the upstream specs the chart's recipes pin; the `GitPush` and `Run` rows were not called
against a live organization for this section.

**What happens, in order.** The controller sends the create and Azure DevOps accepts it. The
controller then writes the new id into the CR's status, and that write fails (for example it loses
a race with another writer). The object now exists and the CR does not know its id. Read from
oasgen-provider 1.10.0 (commit `9a80e56a`, `go/rest-dynamic-controller/internal/controllers`):

1. The create path logs the failed status write and reports the create as requested, so it is not
   sent again (`restResources.go:1671-1679`, called from `restResources.go:2179`).
2. The next observe cannot build its `get`, because the id is empty. These kinds declare no
   `findby`, so there is no second route (`restResources.go:436-450`).
3. The controller finds that a create was already attempted, from the `krateo.io/external-create-*`
   annotations or the Ready condition (`existence.go:97-121`, used at `restResources.go:451`), and
   that the last create did not fail (`existence.go:49-55`, used at `restResources.go:497`). It does
   not report the object as absent, which is what would send a second create.
4. Because the kind declares a `get`, it sets `Ready=False` with reason `NoIdentifierRecorded` and
   returns an error (`restResources.go:525-543`). That repeats on each reconcile that reaches this branch.

**So the risk is one orphaned object, not a duplicate per retry**, as far as this code path goes:
the POST succeeded and only the status write failed.
The guard in step 3 depends on those annotations or conditions being readable. The annotations
are written by unstructured-runtime, which this chart's source reading did not cover; step 1's
comments cite its `worker.go` (`restResources.go:1619-1630`; the stamp that closes the create is
described at `restResources.go:1651-1655`). The same comment block says a retried
create "would produce" a duplicate on a vendor without a uniqueness constraint, and Azure DevOps
accepts an identical create on `Run`, `PolicyStatus` and `CheckTask` (see the 0.76.0 entry
below). An older release did duplicate on this path: the guard's own comment records 5 of 5 duplicated
at Azure DevOps before it covered the annotations (`existence.go:84-87`).

**A different case, not covered here:** the create response is lost, so the POST itself returns an
error (a network failure or a timeout). The controller does not know whether Azure DevOps made the
object. That case is described in the 0.76.0 entry below, and nothing in this section applies to it.

**How to spot it.** On a CR that was just created:

- `status.id` (`status.pushId` on `GitPush`) is empty after the create was attempted, and
  `kubectl get <kind> <name> -o jsonpath='{.status.id}'` prints nothing.
- A Warning Event with reason `ResourceCreated` and a message that begins "the external resource
  was created but its status could not be written". On 1.8.3 its last words are "status will be
  repopulated on the next reconcile", which do not hold for these six kinds. On 1.11.0 and later
  the text for these six kinds is "the external resource was created but its status could not be
  written (<error>); the create will not be retried and status will NOT be repopulated, because
  every get/findby of this kind is addressed by a field only the create's response records: the
  external resource is ORPHANED. Find it at the vendor and either reconcile it manually or delete
  it" (read from the 1.11.0 source, `restResources.go:1688-1692`; observed on 1.11.0 on `PolicyStatus`,
  5 of 5 CRs in a planted status-write race, 0 with the 1.8.3 text).
- `Ready=False`, reason `NoIdentifierRecorded`, and a `Synced` message saying the resource "MAY
  EXIST and be unreferenced".
- In the controller log, on 1.8.3 an ERROR line "The create reached the vendor but its status write
  failed; reporting the create as requested so it is not retried", followed on each reconcile by an
  INFO line "Refusing to assume up-to-date: no identifier was ever recorded". On 1.11.0 and later
  the ERROR line for these six kinds is "The create reached the vendor but its status write failed,
  and this kind has no route to find the object again without that status; the external resource
  is ORPHANED. Reporting the create as requested so it is not retried, but status will NOT be
  repopulated" (read from the 1.11.0 source, `restResources.go:1684-1687`; observed on 1.11.0 on
  `PolicyStatus`: the ORPHANED log line for 5 of 5 CRs). The 1.11.0 controller chooses between this
  text and the old one per kind (`hasRecoveryRoute`, `recovery_route.go:42`, oasgen-provider issue
  1203). That the other five kinds take the ORPHANED branch follows from reading that function
  against the generator's `ObserveAddressedByCreatePopulatedStatus` rule, which it negates; only
  `PolicyStatus` was run.

**Clean up.** Find the object first, then pick one of the two routes. Do not delete the CR to clear
the condition: that leaves the object behind. A plain `kubectl delete` releases the CR and keeps
the object (measured on 0.86.0, see the 0.86.0 entry below).

- **Adopt it** (measured remedy: `PolicyStatus` on 0.72.0, then again on 0.73.0, 0.74.0 and 0.76.0): write the id into the field the
  kind's `get` reads, as in the `kubectl patch ... --subresource=status` example in the 0.71.0 known
  issue below. `GitPush` reads `status.pushId`; writing it there was not measured.
- **Remove it** in Azure DevOps, if the CR is also being removed. Per kind:
  - `PolicyBuildValidation`, `PolicyRequiredReviewers`, `PolicyStatus`: list
    `policy/configurations` (7.1), find the configuration by its type, scope and settings, and
    `DELETE policy/configurations/{configurationId}`. A configuration carries no name.
  - `CheckTask`: list `pipelines/checks/configurations` (7.1-preview.1) with the `resourceType` and
    `resourceId` of the protected resource, and `DELETE pipelines/checks/configurations/{id}`. The
    list returns every check on that resource.
  - `Run`: list `pipelines/{pipelineId}/runs` (7.1). The chart declares no delete for `Run`, and a run
    is history that stays when its CR is removed. Whether Azure DevOps can delete a run through the
    pipelines API was not checked. Adopting it is the practical route.
  - `GitPush`: list `git/repositories/{repositoryId}/pushes` (7.1), filtered by `refName` or
    `searchCriteria.fromDate`. The chart declares no delete for it, and what undoing a push means
    (moving the ref back) was not checked.

**Why a `findby` cannot close this.** A `findby` must pick out one object from a spec field, and none
of these six list endpoints can. The checks list filters by the protected resource, not by check,
the policy list by scope and type, which many configurations share, and the run list has no field a
spec could supply. For the push list, `refName` plus the ref's previous commit
(`refUpdates[].oldObjectId` in the request body) narrows it to one push in practice, but not
reliably: a ref deleted and recreated from the all-zeros commit repeats the pair, so it is not a
sound `findby` (reasoning, not measured). oasgen-provider cannot fix it by configuration either. It reports the
risk when it generates the CRD, as the warning `ObserveAddressedByCreatePopulatedStatus` from
oasgen-provider 1.10.0, on exactly these six kinds
([oasgen-provider#1184](https://github.com/krateo-platformops/oasgen-provider/issues/1184), open).
This chart pinned 1.8.3 until 0.26.0, which does not print the warning: the warning first appears in 1.10.0.
Counting `ObserveAddressedByCreatePopulatedStatus` among each release's CRD-generation warnings for
this chart's 25 RestDefinitions (measured): 1.8.3 0 of 53, 1.9.0 0 of 56, 1.10.0 6 of 62. That
absence is not an absence of the risk: the failure path above exists on 1.8.3 too
(`createReachedTheVendor` is identical in 1.8.3 and 1.10.0). 1.11.0 changes only the message text
of that path (oasgen-provider issue 1203), not the behaviour.

### The default queue of a Pipeline

From chart 0.38.0 a `Pipeline` takes `spec.queue.name`: the project's agent queue that the pipeline uses by default
(**Project settings** > **Agent pools**). A new project has one called `Azure Pipelines`.

```yaml
spec:
  queue: {name: Azure Pipelines}
```

Set it. A pipeline with no default queue cannot be started: Azure DevOps refuses the run with HTTP 400
`No pool was specified.`, also when the pipeline's YAML names a pool or uses `pool: server`. A `Run` of such a pipeline
never becomes `Ready`. Charts before 0.38.0 create pipelines that way.

- **Repairing a pipeline that exists:** upgrade, then add `spec.queue` to its resource. Check first that the upgraded
  definition has reached your cluster: `kubectl explain pipelines.azuredevops.krateo.io.spec.queue` must answer.
- **The name must be exact.** A name that does not exist is refused with HTTP 400 `Agent pool <name> was not found.`
- **Without `spec.queue`, a queue set by hand is lost.** An update replaces the whole definition. When the chart changes
  a pipeline whose resource has no `spec.queue`, a queue set in Azure DevOps (in the UI, or before you adopted the
  pipeline) is removed, and the pipeline stops running. The queue alone is not compared then, so it is not reported as
  drift. Put the queue in the resource.
- **With `spec.queue`**, another queue, or none, at Azure DevOps counts as drift and the pipeline is updated.

### Fixed in 0.38.0: a Pipeline changed outside its resource

Up to chart 0.37.0 the controller read a pipeline at the revision it had seen last, not at the latest one. So, after
somebody changed a pipeline in Azure DevOps:

- the resource stayed `Ready` and the change was not reported or undone;
- a later change of the resource was refused with `Cannot update outdated pipeline definition version`.

From 0.38.0 the controller reads the latest revision.

**Before you upgrade:** differences that went unnoticed are found now, and the pipeline is set back to what its resource
says. Compare the name, folder, YAML file, repository and default branch of each pipeline with its resource, and put the
values you want to keep in the resource. Also set `spec.queue`: an update removes a queue the resource does not name
([above](#the-default-queue-of-a-pipeline)).

### Acting on a pipeline run's outcome

`Ready=True` on a `Run` means the run exists in Azure DevOps, not that it succeeded. To act on the
outcome, gate on `status.state=completed` and `status.result` (`succeeded`, `failed`, `canceled`):

```sh
kubectl wait runs.azuredevops.krateo.io/<name> --for=jsonpath='{.status.result}'=succeeded
```

Measured in run runout1 (1.8.2, agentless pipelines): `state` `inProgress` with `result` empty, then
`completed` with the result; `Ready` was `False`/`Creating` for about 10 s, then `True` while the run
was still in progress. See the [log](log.md).

Pipelines whose jobs need a build agent work the same way. Measured 2026-12-22 on oasgen-provider 1.18.0: a `Run` of a
pipeline with `pool: vmImage: ubuntu-latest` reached `completed`/`succeeded` on the resource and in Azure DevOps, a
Microsoft-hosted agent ran the job, and there was exactly one run. In a private project, Microsoft-hosted agents need a
parallel job: without one, Azure DevOps fails the run with "No hosted parallelism has been purchased or granted".

### Upgrading oasgen-provider to 1.26.2

Chart 0.39.1 pins oasgen-provider 1.26.2. It changes no RestDefinition, and both charts' floors stay `>= 1.21.0`.

Go straight to 1.26.2. 1.26.0 lacks a dependency update that closes known advisories
([release notes](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.26.1)), and 1.26.1 can log a secret
value in an encoded form, for example JSON-escaped
([release notes](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.26.2)). Never install 1.24.1.
Coming from 1.21.0 or older, read [Upgrading to 1.22.0](#upgrading-oasgen-provider-to-1220) too: do not change
referenced Secrets while you upgrade.

**Check the RestDefinition names before you upgrade.** This lists the ones of exactly 62 characters, which 1.26.2 does
not repair ([the names that give it](../chart/README.md#a-name-of-exactly-62-characters),
[oasgen-provider#1431](https://github.com/krateo-platformops/oasgen-provider/issues/1431)). It changes nothing, and needs
`jq`:

```sh
kubectl get restdefinitions.ogen.krateo.io -A -o json |
  jq -r '.items[] | select((.metadata.name | length) == 62) | "\(.metadata.namespace)/\(.metadata.name)"'
```

It must run without an error and print nothing. If it lists any, those kinds will not deploy on 1.26.2 either.

Steps 1 and 2 upgrade oasgen-provider. `helm list -A` shows your release names and namespaces; put yours if they differ.
Without `-f` or `--set`, `helm upgrade` keeps the values you set before. If you pass any, the others are dropped unless you
also pass `--reset-then-reuse-values` (helm 3.14 or later).

1. The CRDs:

   ```sh
   helm upgrade oasgen-provider-crds oci://ghcr.io/krateo-platformops/charts/oasgen-provider-crds \
     --version 1.26.2 --namespace krateo-system
   ```

2. The provider:

   ```sh
   helm upgrade oasgen-provider oci://ghcr.io/krateo-platformops/charts/oasgen-provider \
     --version 1.26.2 --namespace krateo-system
   ```

3. The chart, then the config chart. Installed with helm:

   ```sh
   helm upgrade ado oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog \
     --version 0.39.1 --namespace krateo-system
   helm upgrade ado-config oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog-config \
     --version 0.39.1 --namespace krateo-system
   ```

   Installed through Krateo, change the version in each `CompositionDefinition` instead:

   ```sh
   kubectl patch compositiondefinition azuredevops-provider-kog -n krateo-system --type=merge \
     -p '{"spec":{"chart":{"version":"0.39.1"}}}'
   ```

   It is through when `helm list -n krateo-system` shows chart `azuredevops-provider-kog-0.39.1` as `deployed` and
   `kubectl get restdefinitions -n krateo-system` shows every one `Ready`. Only then:

   ```sh
   kubectl patch compositiondefinition azuredevops-provider-kog-config -n krateo-system --type=merge \
     -p '{"spec":{"chart":{"version":"0.39.1"}}}'
   ```

   It is through when `helm list -n krateo-system` shows chart `azuredevops-provider-kog-config-0.39.1` as `deployed`.

What changes (source-read, 1.24.2 to 1.26.2):

- Every generated controller restarts once, with the new image.
- A controller that is not ready because its RBAC was deleted, or because it runs an older render, is now repaired by
  oasgen-provider itself.
- The controllers' pods may take up to 75 seconds to stop (before: the Kubernetes default of 30).

For everything else, read the release notes of oasgen-provider
[1.25.0](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.25.0),
[1.26.0](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.26.0),
[1.26.1](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.26.1) and
[1.26.2](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.26.2).

Measured with these steps (2027-01-01, kind, Kubernetes 1.36, core-provider 2.13.206 where Krateo installs, a stand-in for
Azure DevOps, one run each, with chart 0.39.0, which installs the same objects as 0.39.1):

| From | Installed as | RestDefinitions Ready, before and after |
|---|---|---|
| 1.21.0, chart 0.33.1 | helm, `azuredevops-provider-kog` (two names over 52 characters) | 25 of 25, 25 of 25 |
| 1.24.2, chart 0.38.0 | Krateo, `ado` | 25 of 25, 25 of 25 |
| 1.24.2, chart 0.38.0 | Krateo, `azuredevops-provider-kog` (eight names over 52 characters) | 25 of 25, 25 of 25 |
| 1.26.1, chart 0.39.0 (steps 1 and 2 only) | Krateo, `ado` | 25 of 25, 25 of 25 |
| 1.25.0, chart 0.35.0 | Krateo, `azuredevops-provider-kog` | 17 of 25, 25 of 25 |

- No CRD, RestDefinition or generated controller's ServiceAccount was replaced, and no container restarted on its own.
- In the last row steps 1 and 2 alone were enough: all 25 were `Ready` about 3 and a half minutes after step 1 began.
- Where the name is `ado`, and in the first row, the config chart was installed too, with one object each of 24 kinds (not
  `GitPush`): no object or Configuration was replaced, and every object was seen by its controller before, after, and
  after a change.

#### Going back from 1.26.2

- **To 1.26.1.** `oasgen-provider`, then `oasgen-provider-crds` (the commands of steps 2 and 1 with that version); the
  charts can stay. Measured through Krateo with `ado` and objects of 24 kinds: 25 of 25 `Ready`, nothing replaced.
- **To 1.24.2.** In this order: the chart and the config chart to 0.38.0 (step 3 with that version), then
  `oasgen-provider` to 1.24.2, then `oasgen-provider-crds` (the commands of steps 2 and 1 with that version).
  Measured through Krateo with `ado` and objects of 24 kinds: 25 of 25 `Ready`, nothing replaced.
- **To 1.21.0.** Follow [Going back to 1.21.0](#going-back-to-1210). Measured with helm, from 1.26.2 with chart 0.39.0:
  25 of 25 `Ready`, nothing replaced, also after the charts went back to 0.33.1.

### Upgrading oasgen-provider to 1.24.2

This is an older version. This chart version pins 1.26.2: see
[Upgrading oasgen-provider to 1.26.2](#upgrading-oasgen-provider-to-1262).

Charts 0.36.0 to 0.38.0 pin oasgen-provider 1.24.2, and both charts' floors stay `>= 1.21.0`. Of these, only 0.38.0
changes a RestDefinition: `Pipeline` gains [the default queue](#the-default-queue-of-a-pipeline).

**Never install 1.24.1**: its charts are stamped 1.24.1 and run 1.25.0's images
([release notes](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.24.1)). If a RestDefinition name
is longer than 52 characters, do not go to 1.25.0, which does not have the repair: 1.24.2, and 1.26.0 or later, have it.

**Check the RestDefinition names before you upgrade.** This lists the ones of exactly 62 characters, which 1.24.2 does
not repair ([the names that give it](../chart/README.md#a-name-of-exactly-62-characters)). It changes nothing, and needs
`jq`:

```sh
kubectl get restdefinitions.ogen.krateo.io -A -o json |
  jq -r '.items[] | select((.metadata.name | length) == 62) | "\(.metadata.namespace)/\(.metadata.name)"'
```

It must run without an error and print nothing. If it lists any, those kinds will not deploy on 1.24.2 either.

Steps 1 and 2 upgrade oasgen-provider. `helm list -A` shows your release names and namespaces; put yours if they differ.
Without `-f` or `--set`, `helm upgrade` keeps the values you set before. If you pass any, the others are dropped unless you
also pass `--reset-then-reuse-values` (helm 3.14 or later).

1. The CRDs:

   ```sh
   helm upgrade oasgen-provider-crds oci://ghcr.io/krateo-platformops/charts/oasgen-provider-crds \
     --version 1.24.2 --namespace krateo-system
   ```

2. The provider:

   ```sh
   helm upgrade oasgen-provider oci://ghcr.io/krateo-platformops/charts/oasgen-provider \
     --version 1.24.2 --namespace krateo-system
   ```

3. The chart, then the config chart. Installed with helm:

   ```sh
   helm upgrade ado oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog \
     --version 0.38.0 --namespace krateo-system
   helm upgrade ado-config oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog-config \
     --version 0.38.0 --namespace krateo-system
   ```

   Installed through Krateo, change the version in each `CompositionDefinition` instead:

   ```sh
   kubectl patch compositiondefinition azuredevops-provider-kog -n krateo-system --type=merge \
     -p '{"spec":{"chart":{"version":"0.38.0"}}}'
   ```

   It is through when `helm list -n krateo-system` shows chart `azuredevops-provider-kog-0.38.0` as `deployed` and
   `kubectl get restdefinitions -n krateo-system` shows every one `Ready`. Only then:

   ```sh
   kubectl patch compositiondefinition azuredevops-provider-kog-config -n krateo-system --type=merge \
     -p '{"spec":{"chart":{"version":"0.38.0"}}}'
   ```

   It is through when `helm list -n krateo-system` shows chart `azuredevops-provider-kog-config-0.38.0` as `deployed`.

What changes (source-read, 1.24.0 to 1.24.2): the labels of each controller's key Secret are shortened when they would
pass 63 characters. The Secret's name does not change.

Measured with these steps (2026-12-29, kind, Kubernetes 1.36, core-provider 2.13.194 where Krateo installs, a stand-in for
Azure DevOps, one run each):

| From | Installed as | RestDefinitions Ready, before and after |
|---|---|---|
| 1.21.0, chart 0.33.1 | helm, `azuredevops-provider-kog` (two names over 52 characters) | 25 of 25, 25 of 25 |
| 1.24.0, chart 0.35.0 | Krateo, `ado` | 25 of 25, 25 of 25 |
| 1.24.0, chart 0.35.0 | Krateo, `azuredevops-provider-kog` (eight names over 52 characters) | 17 of 25, 25 of 25 |
| 1.25.0, chart 0.35.0 | Krateo, `azuredevops-provider-kog` | 17 of 25, 25 of 25 |

- No CRD, RestDefinition or controller ServiceAccount was replaced, and no pod restarted on its own.
- In the last two rows steps 1 and 2 alone were enough: all 25 were `Ready` about 3 and a half minutes after step 1 began.
- In the first two rows the config chart was installed too, with one object each of 24 kinds (not `GitPush`): no object or
  Configuration was replaced, and every object was seen by its controller before, after, and after a change.
- From 1.22.0: measured only with test definitions outside this chart. Those stuck with names of 53, 63 and 100 characters
  became `Ready` with steps 1 and 2.

#### Going back from 1.24.2

- **To 1.24.0.** Do not go back if any RestDefinition name is longer than 52 characters: 1.24.0 stops
  updating those. Otherwise, in this order: the chart and the config chart to 0.35.0 (step 3 with that version), then
  `oasgen-provider` to 1.24.0, then `oasgen-provider-crds` (the commands of steps 2 and 1 with that version).
  Measured through Krateo with `ado`: 25 of 25 `Ready`, nothing replaced.
- **To 1.21.0.** Follow [Going back to 1.21.0](#going-back-to-1210). Measured with helm, from 1.24.2 with chart 0.36.0:
  25 of 25 `Ready`, nothing replaced, also after the charts went back to 0.33.1.

### Upgrading oasgen-provider to 1.24.0

Chart 0.35.0 pins oasgen-provider 1.24.0. It changes no RestDefinition, and both charts' floors stay `>= 1.21.0`.

**Check the RestDefinition names before you upgrade.** With oasgen-provider 1.22.0 to 1.25.0, except 1.24.2, a RestDefinition whose
name is longer than 52 characters does not become `Ready` ([the limit](../chart/README.md#keep-the-name-short)). This
lists the ones in the cluster. It changes nothing, and needs `jq`:

```sh
kubectl get restdefinitions.ogen.krateo.io -A -o json |
  jq -r '.items[] | select((.metadata.name | length) > 52) | "\(.metadata.namespace)/\(.metadata.name)"'
```

It must run without an error and print nothing. If it lists any, do not install this version: go to
[1.26.2](#upgrading-oasgen-provider-to-1262) instead (1.24.2 is fine too). Renaming is not a way out: a new release name means new RestDefinitions.

1. `helm upgrade` `oasgen-provider-crds` to 1.24.0.
2. `helm upgrade` `oasgen-provider` to 1.24.0.
3. `helm upgrade` the chart and the config chart to 0.35.0.

Go straight from 1.22.0 to 1.24.0; do not install 1.23.0 in between. On 1.23.0, deleting a refused second copy can
remove RBAC that the working installation needs. See the release notes of oasgen-provider
[1.23.0](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.23.0) and
[1.24.0](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.24.0).

What changes (source-read):

- A controller reads the RestDefinition that owns its CRD (annotation `krateo.io/owned-by-restdefinition`), not the
  first one of the kind by name.
- Deleting a RestDefinition that does not own the CRD now completes, and leaves the RBAC it shares with the owner.

Measured (kind, Kubernetes 1.36, core-provider 2.13.193, chart 0.33.1, update from 1.22.0 and back):

- With one installation: no CRD or RestDefinition is replaced; oasgen-provider and the 25 controllers restart. At most
  4 of the 25 RestDefinitions were not `Ready`, in one sample right after the update and one right after going back
  (samples 10 seconds apart).
- A RestDefinition already stuck in deletion is released by the update (see the known issue above).
- Controllers that have resources read their CRD more often: about 360 reads an hour and controller, against none on
  1.22.0 (measured on three controllers with one resource each, over 20 minutes).

The update does not reliably repair a cluster whose controllers already lost their RBAC (upstream
[#1394](https://github.com/krateo-platformops/oasgen-provider/issues/1394)). From oasgen-provider 1.25.0, 1.26.2
included, a controller that is not ready because its RBAC was deleted is repaired (source-read).

Measured 2026-12-26 against a real Azure DevOps organization (kind, Kubernetes 1.36, core-provider 2.13.193), starting
with chart 0.34.1 on 1.22.0 and six live objects (TeamProject, GitRepository, GitPush, Pipeline, Environment,
PipelinePermission), then updating oasgen-provider to 1.24.0 and the charts to 0.35.0:

- The custom resources, RestDefinitions and CRDs kept their uids, and the objects their Azure DevOps ids. After each of
  the two updates Azure DevOps listed the same projects, repositories, pipelines and environments, none added and none
  missing.
- With those objects there, a second installation was refused, in another namespace and in the same one.
- Afterwards the same objects were changed (project description, repository name, environment description, pipeline
  permission revoked) and deleted.

Not covered: the other 19 kinds, an update under load, and removal in a wrong order.

### Upgrading oasgen-provider to 1.22.0

Chart 0.34.0 pins oasgen-provider 1.22.0. It changes no RestDefinition, and both charts' floors stay `>= 1.21.0`: the
chart also installs on 1.21.0 (source-read), which keeps the old rotation detection.

**Do not change referenced Secrets while you upgrade** (see "One change can be missed" below).

**Check the RestDefinition names before you upgrade.** With oasgen-provider 1.22.0 to 1.25.0, except 1.24.2, a RestDefinition whose
name is longer than 52 characters does not become `Ready` ([the limit](../chart/README.md#keep-the-name-short)). This
lists the ones in the cluster. It changes nothing, and needs `jq`:

```sh
kubectl get restdefinitions.ogen.krateo.io -A -o json |
  jq -r '.items[] | select((.metadata.name | length) > 52) | "\(.metadata.namespace)/\(.metadata.name)"'
```

It must run without an error and print nothing. If it lists any, do not install this version: go to
[1.26.2](#upgrading-oasgen-provider-to-1262) instead (1.24.2 is fine too). Renaming is not a way out: a new release name means new RestDefinitions.

1. `helm upgrade` `oasgen-provider-crds` to 1.22.0.
2. `helm upgrade` `oasgen-provider` to 1.22.0.
3. `helm upgrade` the chart and the config chart to 0.34.0.

What changes:

- A write to a referenced Secret that leaves the value unchanged, such as a new label, no longer sends the password or
  token again.
- Every generated controller restarts, and each resource with a Secret reference reports `AdoptedWithoutComparison` once.
- Each generated controller gets a key Secret, and the provider may now `create` Secrets.
- `GO-2026-7051` (`golang.org/x/net`) is fixed (oasgen-provider release notes).

### Secret rotation detection from oasgen-provider 1.22.0

This comes from oasgen-provider, so it applies to any chart version running on 1.22.0 or later. It concerns the four
`ServiceEndpoint*` kinds; the other 21 reference no Secret. Details are in oasgen-provider's
[resolver digest page](https://github.com/krateo-platformops/oasgen-provider/blob/1.22.0/go/oasgen-provider/docs/resolver-digest.md).
The figures marked "measured on 1.22.0" come from a test API with its own kinds, not from this chart's kinds or Azure
DevOps.

- **The digest is keyed.** Up to 1.21.0 it follows the Secret's `resourceVersion`, so any write to the Secret, a label
  included, sends an update. From 1.22.0 it follows the referenced value, and `status.resolvedResolversDigest` reads
  `v2:<key-id>:<hmac>` (source-read).
- **New Secret per generated controller:** `<restdefinition>-controller-digest-key`, in the controller's namespace. The
  provider creates it and the controller may only `get` that one Secret. To create it, the provider's ClusterRole gains
  `create` on Secrets, cluster-wide. Reading is not new: a rule for all resources already lets the provider `get`,
  `list` and `watch` them, Secrets included, on 1.21.0 as well (source-read). Deleting a RestDefinition leaves its key
  Secret behind, so removing this chart leaves one per kind; the package README says how to delete
  [them](../chart/README.md#what-stays-after-removal) without touching another provider's.
- **Condition `ResolverDigestRecorded`** (source-read):
  - `DigestRecorded` (`True`): the digest is recorded and compared.
  - `AdoptedWithoutComparison` (`True`): the old digest could not be compared, so the current values were taken as the
    baseline and nothing was sent. Expected once per resource after the upgrade. A later push does not clear it.
  - `DigestKeyUnavailable` (`False`): the controller cannot read its key, so a changed value is not detected. Create and
    update still work. Reported after a grace time of 2 minutes (`rdc.env.REST_CONTROLLER_DIGEST_KEY_GRACE` on the
    `oasgen-provider` chart).
  - `DigestFieldAbsent` (`False`): the CRD does not declare the status field.
- **One change can be missed** (source-read, not measured). A Secret value changed between the old controller's last pass
  and the new controller's first pass is adopted and **not sent**. **Do not change referenced Secrets during the
  upgrade.** The same applies when the key Secret is lost and the controller restarts. If a value did change then, push
  it as below once the resource is `Ready`.
- **Measured on 1.22.0**, updated from 1.21.0:
  - the update, with no value changed: 0 writes;
  - a referenced value changed: 1 write;
  - a change to the Secret that leaves the value alone: 0 writes (1.21.0: 1);
  - a controller restarted without its key Secret: `DigestKeyUnavailable` after the 2 minutes of grace (seen at
    153 seconds), 0 writes, and it recovers without one;
  - the key Secret deleted while the controller ran: back after 10 seconds, 0 writes.
- **One known needless write** (oasgen-provider#1373, not measured on this chart): removing a referenced entry from a
  Secret and restoring it with the same value sends one update.
- **Deliberate push** (measured on 1.21.0 and on 1.22.0-rc3: exactly one write). It sends the value
  now in the Secret and needs `patch` on the resource's `/status` subresource:

  ```sh
  kubectl patch <plural>.<group> <name> -n <namespace> --subresource=status --type=merge \
    -p '{"status":{"resolvedResolversDigest":"v2:force"}}'
  ```

  On 1.22.0 these do **not** push: an emptied or removed field, a bare 64-hex value, and a well-formed `v2` digest under
  another key id (source-read). On 1.21.0 it differs: a bare 64-hex value that is not the computed digest **does** push.

#### Going back to 1.21.0

Without preparation, each resource with a Secret reference gets one write (measured on 1.22.0: 5 of 5 resources, one
write each), which overwrites whatever was changed in Azure DevOps since. oasgen-provider's
[`hack/resolver-digest-wayback.py`](https://github.com/krateo-platformops/oasgen-provider/blob/1.22.0/hack/resolver-digest-wayback.py)
clears the digests first; with it there were 0 writes (measured on 1.22.0 with 18 resources; in the control without it,
5 of 5 were written).
The order matters:

1. Stop the provider (scale it to 0). If it runs, it starts the controllers again.
2. Stop the generated controllers (`kubectl scale deploy --replicas=0`; they carry the label `ogen.krateo.io/api-group`).
3. Run the script without `--apply` (dry run), then with `--apply`. If it exits non-zero, do not continue.
4. Install 1.21.0: **`oasgen-provider` first, then `oasgen-provider-crds`**. The chart can stay (0.34.0 or later): its floor
   is `>= 1.21.0`.
5. Check that the provider and the controllers are running again.

The key Secrets are then unused and can be deleted.

### Upgrading oasgen-provider to 1.21.0

Chart 0.33.0 pins oasgen-provider 1.21.0. From chart 0.32.0 on oasgen-provider 1.20.0.

**Chart 0.33.0 needs oasgen-provider 1.21.0 or later.** Its `TeamProject` update declares `omitUnchanged: [name]`, a field
that the RestDefinition CRD has from 1.21.0. Both charts declare the floor `>= 1.21.0` (`krateo.io/requires-oasgen-provider`
and `krateo.io/requires-oasgen-provider-crd`), which the Krateo installer's floor gate reads.

**Check first, before you upgrade.**

- No `TeamProject` should have an update pending (`kubectl get teamprojects.azuredevops.krateo.io -A`: wait for `Ready=True`).
  An update that the older controller started has already lost `status.id`, and 1.21.0 does not restore it: if that
  operation is a rename and it fails, a second project is still created
  (measured on a stub vendor, upgrading from 1.18.0; 1.20.0 has the same update code, from its source). See
  [Fixed in 0.33.0](#fixed-in-0330-a-failed-teamproject-rename-could-create-a-second-project).
- If you set `rdc.image.tag` in the `oasgen-provider` values, remove it. A controller older than 1.21.0 does not act on
  `omitUnchanged` and still has the fault above (source-read).

Then, in this order:

1. `helm upgrade` `oasgen-provider-crds` to 1.21.0.
2. `helm upgrade` `oasgen-provider` to 1.21.0.
3. `helm upgrade` the chart and the config chart to 0.33.1.

**The order matters.** Source-read: the 1.21.0 CRDs chart adds `omitUnchanged` to a verb of the RestDefinition CRD. A CRD that
does not have the field drops it without an error. What helm does when chart 0.33.0 is installed against the older CRD
was not measured, so do not count on an error. To check that the field arrived (the RestDefinition is named
`<release>-teamproject`; the command has the release name `ado`, so put yours); the answer must be `["name"]`:

```sh
kubectl -n krateo-system get restdefinition ado-teamproject \
  -o jsonpath='{.spec.resource.verbsDescription[?(@.action=="update")].omitUnchanged}'
```

**Going back to an older oasgen-provider.** First `helm upgrade` this chart and the config chart to 0.32.0, then downgrade
`oasgen-provider` and its CRDs. An older CRD drops `omitUnchanged` from a RestDefinition that declares it, without an
error, and upgrading the CRDs again does not bring it back (upstream release notes): the chart must be applied again.
If chart 0.33.0 or 0.33.1 stayed installed, `helm upgrade` to the same version again may not restore the field, because Helm 3 compares the
two chart renders, not the live object, for a custom resource (read from Helm's source, not run): upgrade to 0.32.0 and
then to 0.33.1, and check with the command above. An older controller also has again the fault of
[Fixed in 0.33.0](#fixed-in-0330-a-failed-teamproject-rename-could-create-a-second-project).

**Every generated controller restarts.** The controller image follows the `oasgen-provider` version, so each generated
controller's Deployment (25 here) gets a new image (upstream release notes).

What else 1.21.0 changes (source-read, from the release notes and the compare): audit records name the actor, verb,
resource and cause; a request refused by the endpoint policy is recorded as denied, with the message
`external write denied by the endpoint policy: ...`, and no longer as failed; generated controllers get a
`POD_SERVICE_ACCOUNT` variable; calls to snowplow carry a W3C `traceparent` header (this chart makes none).

**Still open** on 1.21.0: helm prints an `rdc.endpointAllowlist` entry that it refuses, credential included
([oasgen-provider#1336](https://github.com/krateo-platformops/oasgen-provider/issues/1336), see the
[1.20.0 section](#upgrading-oasgen-provider-to-1200)).

Measured (kind, Kubernetes 1.36, 2026-12-23; upgrade 1.20.0 to 1.21.0 with chart 0.32.0 installed; Azure DevOps was the
real service): 195 checks in 12 suites, 0 failed; 25 of 25 RestDefinitions `Ready`; a `GitRepository` created on 1.20.0
kept its id. Chart 0.33.0 itself was not installed in that run: `omitUnchanged: [name]` was set by patching the live
`TeamProject` RestDefinition of chart 0.32.0 (see [TeamProject name on update](#teamproject-name-on-update)). Over four
`TeamProject` updates, 449 samples of `status.id` had 0 missing and 0 different.

### Upgrading oasgen-provider to 1.20.0

Chart 0.32.0 pins oasgen-provider 1.20.0. From chart 0.31.0 on oasgen-provider 1.19.0.

**Check first, before you upgrade.** Look in the values you give the `oasgen-provider` chart for an
`rdc.endpointAllowlist` entry that contains `@`, such as `https://user:password@host`. On 1.19.0 the controller refuses such an
entry at runtime and sends no writes at all. From 1.20.0 the chart's values schema (`^[^@]*$` on each entry) refuses it when
helm installs or upgrades, so helm tells you and nothing reaches the cluster. Measured: `helm template` of the published
1.20.0 chart with one such entry stops with `at '/rdc/endpointAllowlist/0': '...' does not match pattern '^[^@]*$'`, and the same
chart with bare hosts renders. The message quotes the entry, so a credential in it appears in helm's output (and in a CI log that
keeps it): treat it as disclosed, rotate it, and write the host alone. This is a known issue in 1.20.0,
[oasgen-provider#1336](https://github.com/krateo-platformops/oasgen-provider/issues/1336). Helm validates the same schema on install and upgrade (helm
behaviour; only `template` was run here). This chart sets no allowlist.

Then, in this order:

1. `helm upgrade` `oasgen-provider-crds` to 1.20.0.
2. `helm upgrade` `oasgen-provider` to 1.20.0.
3. `helm upgrade` the chart and the config chart to 0.32.0.

**The order matters this time.** The 1.20.0 CRDs chart changes the RestDefinition CRD: it gains an optional field,
`conflictNotCreatedBody` on a verb (source-read: 36 added lines in the CRD template of `oasgen-provider-crds`; the CRD sits in the
chart's `templates/`, which the measured 1.20.0 chart confirms, so `helm upgrade` applies it). Run provider 1.20.0 against the old
CRD and the API server prunes that field from any RestDefinition that sets it, silently, as documented for
[`conflictNotCreated` below 1.6.0](#fixed-in-0230-a-feed-re-applied-while-its-name-is-reserved-completes-by-itself). This chart sets neither
`conflictNotCreatedBody` nor anything else new, so chart 0.32.0 itself would work either way; the order protects RestDefinitions
you write yourself.

Chart 0.32.0 changes no RestDefinition. Its floors stayed `>= 1.16.0` (`krateo.io/requires-oasgen-provider` and
`requires-oasgen-provider-crd`): the chart does not use the new field. `hack/render-check.py` is unchanged and runs against the
`oasgen-render` of the 1.20.0 image.

**Every generated controller rolls once.** Source-read, `helm/oasgen-provider/assets/rdc/deployment.yaml` in the 1.19.0...1.20.0
compare: the pod template of each generated controller (25 here) now carries `app.kubernetes.io/name`, `instance`, `version`,
`component`, `part-of` and `managed-by`, plus `ogen.krateo.io/api-group` (the API group, `azuredevops.krateo.io` here); the
Deployment's own metadata gets the `ogen.krateo.io/api-group` label too. Before, the pods carried only the name label. A change to the pod
template makes every Deployment create a new ReplicaSet, so all 25 controllers restart once, at the same time, when the
`oasgen-provider` upgrade re-applies them. Upstream's comment says the Lease of oasgen-provider#771 makes that a handover rather
than a gap; that was not tested here. The Deployment's `spec.selector.matchLabels` is not in the diff: it stays the single name label
(it is immutable, so the upgrade could not apply otherwise), and the new labels are only a superset on the pod template. Nothing in
this chart's docs, runbook or examples selects controllers or pods by label: they use `deploy/ado-<kind>-controller`. After
the upgrade each controller has one more ReplicaSet in `kubectl rollout history`; the
[missed-rollout check](#known-issue-a-controller-can-miss-a-rollout-after-an-rdcenv-change-measured-1-in-22-changes-on-1160)
should expect it. A pod replacement during a planned rollout is not a container restart, and the runbook's A1 baseline excludes
planned rollouts.

What else 1.20.0 changes (source-read, from the compare, 5 commits and 24 files): `conflictNotCreatedBody`, a new opt-in gojq
predicate on a create verb, evaluated against the body of a `409` answer; this chart does not use it. A documentation fix: the audit
rows carry trace context only when `OTEL_TRACING_ENABLED` is set. This chart sets no OTEL variable.

The TeamProject same-name rename notice (oasgen-provider#1314) was not fixed in 1.20.0. For chart 0.33.0 see
[TeamProject name on update](#teamproject-name-on-update).

### Upgrading oasgen-provider to 1.19.0

Chart 0.31.0 pins oasgen-provider 1.19.0. From chart 0.30.0 on oasgen-provider 1.18.0.

**Check first, before you upgrade.** Look in the operator's endpoint allowlist (`rdc.endpointAllowlist` in the
`oasgen-provider` values) for an entry that contains `@`, such as `https://user:password@host` or `https://TOKEN@host`.
If there is one, remove the credential and leave the bare host. Measured, 1.18.0 against 1.19.0 on one cluster
(2026-12-22): 1.18.0 accepted such an entry silently and the rest of the allowlist worked; 1.19.0 refuses it and then sends
no writes at all until the entry is corrected. Upstream's release notes say the same (breaking change).

Then:

1. `helm upgrade` `oasgen-provider-crds` to 1.19.0.
2. `helm upgrade` `oasgen-provider` to 1.19.0.
3. `helm upgrade` the chart and the config chart to 0.31.0.

Chart 0.31.0 changes no RestDefinition. Source-read, from the 1.18.0...1.19.0 compare (4 commits, 7 files): the compare
touches no file of the `oasgen-provider` or `oasgen-provider-crds` charts, so there is no chart change and no order beyond
the usual CRDs chart, then provider. The floor of chart 0.31.0 stayed `>= 1.16.0`.

**This chart is not affected.** None of its RestDefinitions carries a credential in an address. Checked by grep: the
chart sets no `serverURL` and no allowlist, and the `servers:` entry of each of the 25 OpenAPI documents in
`chart/assets` is one of three bare hosts (`dev.azure.com`, `feeds.dev.azure.com`, `vssps.dev.azure.com`); no
`chart/` or `config-chart/` file contains a URL with an `@` in its authority. The Azure DevOps PAT goes in the
authentication Secret, as before.

What 1.19.0 changes at runtime (source-read, from the compare and issue oasgen-provider#1323): a credential written
into a server address as userinfo (`https://user:password@host`) no longer reaches the audit record, the controller's
log or the Kubernetes events of the custom resource. The address can be `spec.serverURL`, `servers[0]` of the OpenAPI
document, or an allowlist entry. Such an entry is now rejected when the host policy is built, and the userinfo is
replaced by `REDACTED` in whatever the policy returns. A non-numeric port in an allowlist entry is rejected too. Upstream's issue lists 0.50.0 through
1.18.0 as affected: if such an address was ever in use on those versions, treat the credential as disclosed to whoever can
read the logs and events, and rotate it. This upgrade does not clean what was already written.

Measured (one cluster, 2026-12-22, the published 1.18.0 and 1.19.0 charts and images side by side, a minimal RestDefinition
of its own; not this chart's RestDefinitions):

- On 1.18.0 a credential in `spec.serverURL`, in the OpenAPI document's `servers[0]` or in the allowlist showed up in the audit
  record, in the controller's log, and in the events and status of the custom resource. On 1.19.0 it showed up nowhere; the
  messages read `https://REDACTED@host` and "carries credentials in its userinfo, which play no part in reaching a host and
  are never sent: write the host alone and put the credential in the authentication Secret".
- The credential was never sent to the host, on either version. Plain http was measured; https was not.

The TeamProject same-name rename notice (oasgen-provider#1314) was not fixed in 1.19.0. For chart 0.33.0 see
[TeamProject name on update](#teamproject-name-on-update).

### Upgrading oasgen-provider to 1.18.0

Chart 0.30.0 pins oasgen-provider 1.18.0. From chart 0.29.0 on oasgen-provider 1.17.0:

1. `helm upgrade` `oasgen-provider-crds` to 1.18.0.
2. `helm upgrade` `oasgen-provider` to 1.18.0.
3. `helm upgrade` the chart and the config chart to 0.30.0.

Nothing else. Source-read, by comparing the `oasgen-provider` and `oasgen-provider-crds` charts of 1.17.0 and 1.18.0:
they differ only in version metadata (`Chart.yaml`: version, appVersion, image labels, source link). Chart 0.30.0
changes no RestDefinition, so there is no chart change and no order beyond the usual CRDs chart, then provider.
The floor of chart 0.30.0 stayed `>= 1.16.0`: it works on 1.16.0.

What 1.18.0 changes at runtime (source-read, from the 1.17.0...1.18.0 compare and its `docs/log.md`): one behaviour.
When a write the rest-dynamic-controller sends fails at the network level (no HTTP status), the `Message` of
its audit record no longer contains the request URL's path and query. Before, it did. The upstream
log says every release from 0.41.0 through 1.17.0 writes those records, so a cluster on 1.17.0 or older that keeps
audit records may hold request URLs in the messages of failed network-level writes. Upgrading stops new records from
carrying them; it does not clean records already written. Upstream's way to find the affected records without
reading message text: `action = rest.write`, a failure outcome and `status_code = 0`. This chart does not enable or
configure audit output, so whether such records exist on a given cluster depends on that cluster's audit setup.
Nothing in this chart's documentation quotes an audit message.

The TeamProject same-name rename notice (oasgen-provider#1314) was not fixed in 1.18.0. For chart 0.33.0 see
[TeamProject name on update](#teamproject-name-on-update).

Measured (local kind cluster, Kubernetes 1.36, 2026-12-22; upgrade 1.17.0 to 1.18.0 on chart 0.29.0, whose
RestDefinitions are the same as chart 0.30.0's; Azure DevOps was the real service):

- All 25 RestDefinitions were regenerated with the 1.18.0 build stamp. A `GitRepository` created on 1.17.0 stayed
  `Ready` with the same Azure DevOps id.
- 12 of 12 live suites ran on 1.18.0: 194 checks passed, 0 failed.
- Adding and then removing an `rdc.env` entry rolled 25 of 25 controllers both times.
- The audit-message change was not exercised by the regression. A separate probe measured it (local kind cluster,
  2026-12-22, a minimal RestDefinition of its own, audit records exported to a collector): with a host name that does not
  resolve and with a refused connection, the record on 1.17.0 contained the full path and query, and the record on
  1.18.0 contained only the cause (`external write failed: Post: dial tcp ...: connect: connection refused`). On both
  versions a successful write was recorded first, so the audit export was working.

### Upgrading oasgen-provider to 1.17.0

Chart 0.29.0 pins oasgen-provider 1.17.0. From chart 0.28.x on oasgen-provider 1.16.0:

1. `helm upgrade` `oasgen-provider-crds` to 1.17.0.
2. `helm upgrade` `oasgen-provider` to 1.17.0.
3. `helm upgrade` the chart and the config chart to 0.29.0.

Nothing else. The oasgen-provider `helm/` directory (CRDs, values, RBAC) is unchanged between 1.16.0 and 1.17.0
(GitHub compare API: 0 helm files; the control, 1.11.0 to 1.16.0, shows 2), and chart 0.29.0 changes no
RestDefinition, so there is no chart change and no order beyond the usual CRDs chart, then provider. The
floor of chart 0.29.0 stayed `>= 1.16.0`: it works on 1.16.0. The 1.16.0 section below keeps its own order for
upgrades from 1.11.0.

What 1.17.0 changes at runtime, from its `docs/log.md` (source-read): a create declined for a missing
referent is no longer reported as converged (issue 1302), so a resource stalled that way begins creating at
Azure DevOps on the first observe after the upgrade; and a deleting object observed absent is dispatched a
Delete at once. Measured (disposable GKE cluster, Kubernetes 1.36, 2026-12-19; oasgen-provider 1.16.0 to 1.17.0
with chart 0.28.1): every RestDefinition was regenerated by 1.17.0, a resource created on 1.16.0 stayed
`Ready` with the same Azure DevOps id, and all suites passed (194 checks, 0 failures). The regression did not
exercise the 1302 fix: no resource was in that state.

### Upgrading oasgen-provider to 1.16.0

**Chart 0.28.0 needs oasgen-provider 1.16.0 or later.** Chart 0.28.0 declares `pagination` of type
`offsetLimit` on the `PullRequest` RestDefinition, and that type exists only in the 1.16.0 CRDs
(`offsetLimit` first appears in the oasgen-provider CRD reference at tag 1.16.0, not in 1.11.0 to
1.15.0; static reading). Measured on a disposable GKE cluster (2026-12-19): installing chart 0.28.0
on oasgen-provider 1.11.0 fails at install time, because the API server rejects the `PullRequest`
RestDefinition with `spec.resource.verbsDescription[0].pagination.type: Unsupported value:
"offsetLimit": supported values: "continuationToken", "pageNumber"`. So upgrade the CRDs first.
Starting from chart 0.27.0 on oasgen-provider 1.11.0:

1. `helm upgrade` `oasgen-provider-crds` to 1.16.0.
2. `helm upgrade` `oasgen-provider` to 1.16.0, with chart 0.27.0 still installed.
3. Only then `helm upgrade` the chart and the config chart to 0.28.0.

From chart 0.28.1 both charts declare this floor as `krateo.io/requires-oasgen-provider` and `krateo.io/requires-oasgen-provider-crd` annotations (`>= 1.16.0` up to chart 0.32.0; `>= 1.21.0` from chart 0.33.0), which the Krateo installer's floor gate reads.

The wrong order fails loudly at install, with the error above. Nothing half-applied is known, but that
was not measured.

Measured (disposable GKE cluster, Kubernetes 1.36, 2026-12-19): the state between steps 2 and 3, chart
0.27.0 on oasgen-provider 1.16.0, is a working one. All 25 RestDefinitions were regenerated with the 1.16.0
build stamp and were `Ready` (25 of 25), so you can pause there.

Chart 0.28.0 was released on 2026-12-19.

What changes for an operator, from the oasgen-provider 1.16.0 render of this chart (static, no
cluster; `oasgen-render` from the 1.16.0 image, `hack/render-check.py` exits 0, 25 of 25
RestDefinitions render, 0 errors, 64 warnings):

- **observedGeneration on every status.** All 25 status CRDs gain
  `status.conditions[].observedGeneration` (integer, the `.metadata.generation` the condition was set
  from). It is additive; a condition written by an older controller simply lacks it.
- **PullRequest findby now walks pages.** `PullRequest` declared a findby with no pagination block
  although the list operation takes `$skip` and `$top`, so it read exactly one page: a pull request
  past the first page was reported absent and created again. oasgen-provider 1.16.0 warns about that
  shape (`FindByPaginationNotDeclared`), and the chart now declares `pagination` of type
  `offsetLimit` (`$skip` from 0, `$top` 100, ended by an empty page, at most 100 pages). The count
  of 64 warnings is the 65 of an unmodified chart on 1.16.0 minus this one.
- **Do not roll back past oasgen-provider 1.8.2.** oasgen-provider 1.16.0 moves provider-runtime to
  v1.34.0, whose default finalizer is `managedresource.krateo.io/finalizer`. From the oasgen-provider
  1.16.0 `docs/log.md` (issue 1285), read, not run: a build with a provider-runtime older than v1.27.0
  cannot remove it and deletes hang in `Terminating` with no event. provider-runtime is v1.27.0 in
  oasgen-provider 1.8.2, 1.8.3, 1.11.0 and 1.15.0 (their `go.mod`), so rolling back to any of those is
  safe, and v1.21.1 in 1.8.1, so 1.8.1 and older are not. Chart 0.24.0 pinned 1.8.1, so charts 0.24.0
  and every older chart pinned an oasgen-provider that is below that floor; charts 0.25.0 to 0.27.0 pin
  1.8.2, 1.8.3 and 1.11.0. (The same entry also says "older than v1.28.0"; the two sentences
  disagree, and the floor of v1.27.0 follows the sentence that v1.27.0 understands both names.)
- **Warnings.** 64 on 1.16.0, against 62 on 1.11.0. The 1.16.0 detector
  `ObserveAddressedWithoutRecoveryRoute` has 0 findings on this chart.
- **A known issue to read before upgrading a cluster that creates `Queue` CRs by pool name:**
  [a Queue created by pool name does not work today](#known-issue-a-queue-created-by-pool-name-does-not-work-today-oasgen-provider508)
  (oasgen-provider#508, measured on 1.16.0 and not re-measured on 1.17.0, upstream issue still open; the related
  #1302 stall is fixed in 1.17.0).
- **A known issue to read before changing the controllers' environment:**
  [a controller can miss a rollout after an `rdc.env` change](#known-issue-a-controller-can-miss-a-rollout-after-an-rdcenv-change-measured-1-in-22-changes-on-1160).

Live regression (disposable GKE cluster, Kubernetes 1.36, 2026-12-19; upgrade 1.11.0 to 1.16.0, then chart
0.27.0 to 0.28.0; Azure DevOps was the real service):

- **The upgrade.** Chart 0.27.0 on oasgen-provider 1.11.0 had 25 of 25 RestDefinitions `Ready`. After the
  CRDs and then the provider moved to 1.16.0, still on chart 0.27.0, all 25 were regenerated with the
  1.16.0 build stamp. Upgrading the chart and the config chart to 0.28.0 then changed exactly 1
  RestDefinition spec (`PullRequest`) and again regenerated all 25, all `Ready`. The check-build passed
  25 of 25, with 0 reconciler errors and 0 provider restarts. A `GitRepository` created on 1.11.0 stayed
  `Ready` with the same id across both upgrades, and was then deleted at Azure DevOps (a GET returned 404).
- **Suites.** 12 of 12 live suites ran: 194 passed, 0 failed. The status-write refusal control matched,
  the update-path prune events (#972) were 0 with the control OK, and the boot control passed 25 of 25.
- **`observedGeneration`: measured.** It passed on all 17 kinds that had a converged CR.
- **`PullRequest` pagination (supports the new `offsetLimit` block).** With 92 pull requests, every `$skip`
  below 92 returned items and every `$skip` of 92 or more returned none. The control passed: `$top=1` at
  `$skip` 0, 1 and 46 matched the list order. So `$skip` and `$top` are honoured, and no cap was seen up to
  92. A cap above 92 cannot be seen from this list.
- **Create-only fields edited after creation (#91).** `TeamProject.capabilities`,
  `PullRequest.sourceRefName` and `PullRequest.targetRefName` are reported and not applied, as on 1.11.0:
  `Ready=False`, reason `SpecChangeOutsideCompareScope`, the field named in the `Ready` message, the value
  at Azure DevOps unchanged. `GitRepository.parentRepository` was measured on 1.17.0; see
  [Create-only fields (measured)](#create-only-fields-measured).
- **Same-name service connection ([unstructured-runtime#191](https://github.com/krateo-platformops/unstructured-runtime/issues/191)).**
  Azure DevOps again refused a second one with HTTP 409, `DuplicateServiceConnectionException`, leaving 1.
- **`Queue` by `spec.pool.name` (#508): measured, it fails loudly.** See the
  [known issue](#known-issue-a-queue-created-by-pool-name-does-not-work-today-oasgen-provider508).
- **Rollouts.** A change to only a Secret name in `rdc.resources` did not roll the controller (arm A,
  issue 588: on both passes), the same as on 1.11.0. Adding and then removing an `rdc.env` entry did not
  roll every controller: see the next known issue.
- **Unpaged `findby` lists (oasgen-provider issue 1240): not measured on 1.16.0.** The check needs at least 2
  environments in the test project and there were 0, so it gave no verdict. The 1.11.0 measurement stands
  (see the 1.11.0 section below).
- **The #1203 ORPHANED race: not exercised.** No CR lost the race in 5 trials, so there is no result on
  1.16.0; that is not a pass. The 1.11.0 result (5 of 5, `PolicyStatus`) is in the section below.
- **Not measured:** timing baselines (A1 to A9 stay as measured on 1.8.3) and the REST-call volume of the
  now-paged `PullRequest` observe.

### Known issue: a controller can miss a rollout after an `rdc.env` change (measured: 1 in 22 changes on 1.16.0)

Observed once on oasgen-provider 1.16.0 (disposable GKE cluster, 2026-12-19); the cause is not known, and
it is reported upstream. The `rdc.env` of the oasgen-provider chart was changed twice, adding a variable
and then removing it. Each change altered all 25 controller ConfigMaps. On the first change 24 of the 25
controller Deployments rolled. For the `CheckRequiredTemplate` controller the Deployment generation
advanced but no rollout followed (no new ReplicaSet), so it kept running with the previous environment
until the second change rolled it. The second change rolled 25 of 25. On 1.11.0, both changes rolled 25 of
25. One occurrence in two changes: do not read it as a rate.

**Re-measured 2026-12-19** on a disposable GKE cluster (spot nodes; the node guard confirmed no node change
or preemption during any repetition), oasgen-provider 1.16.0 with chart 0.28.0. The same add-then-remove
`rdc.env` change was repeated 3 times, 6 changes in all. All 25 controllers rolled on every change (6 of
6), so the miss did not reproduce. Overall on 1.16.0: 1 miss in 8 changes, 25 controllers each. The cause is
still not known. Upstream has ruled out one candidate explanation using the event record (an update pass
that aborted between the ConfigMap write and the restart), but no other cause is confirmed.

**Measured again on more versions.** A 42-hour soak on 1.16.0 (chart 0.28.1, 2026-12-19 to 2026-12-21) made 14 more
changes with no miss: 1 miss in 22 changes on 1.16.0. On 1.17.0 (4 changes) and 1.18.0 (2 changes) there was no miss
either, which is too few to call it fixed.

Measured detail for operators: on a healthy change each controller Deployment's `metadata.generation`
advances by 2 (the spec write, then the restart). The one miss advanced by 1 with no new ReplicaSet. So the
check is concrete: after an `rdc.env` change, a controller whose Deployment shows no new ReplicaSet and no
`kubectl.kubernetes.io/restartedAt` change did not roll.

After changing `rdc.env`, check that every controller Deployment rolled, for example by comparing
`kubectl get rs` or `kubectl rollout history` before and after. For any that did not, run
`kubectl rollout restart deploy/<controller>`.

### Known issue: deleting an Environment before its checks leaves the check resources stuck (measured)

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
- **Still so on oasgen-provider 1.18.0 (measured 2026-12-22, chart 0.29.0).** With the environment deleted first, all
  four check kinds stayed in `Deleting` with the 403 message for the 5 minutes observed. With the checks deleted first,
  all four checks and then the environment were gone within seconds, and nothing was left at Azure DevOps. The recovery
  below removed the four stuck resources.
- **1.17.0 does not change this either (source, not measured on 1.17.0).** Its faster release of a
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

### TeamProject name on update

Azure DevOps treats a PATCH body that contains `name` as a rename, even to the same name: the audit log records
`Project.UpdateRenameQueued` and `Project.UpdateRenameCompleted`, and project members receive a "project has been
renamed" email (measured 2026-12-20). A PATCH with only `description` sends no rename event.

From chart 0.33.0 the `TeamProject` update declares `omitUnchanged: [name]` (oasgen-provider 1.21.0 or later). The update
leaves `name` out when `spec.name` is unchanged since it was last applied and the last observation found the same name at
Azure DevOps. A rename through `spec.name` is still sent.

Measured 2026-12-23 against Azure DevOps (oasgen-provider 1.21.0, the option set by patching the live RestDefinition of
chart 0.32.0), on the request bodies of the controller:

| Edit | without the option | with the option |
|---|---|---|
| `spec.description` | carries `name` | no `name` |
| `spec.name` (rename) | carries `name` | carries `name` |

Not measured: that the email is no longer sent. That follows from the measurement of 2026-12-20; neither the email nor
the audit log was looked at with the option.

`name` is still sent, and the same-name notice can still occur, when the controller cannot tell that it is safe to leave
it out (source-read):

- on the first update of an adopted project that differed from the CR at adoption;
- when the last observation did not return the same name (for example it was changed in Azure DevOps: sending it
  restores it);
- on a rename.

The comparison is that of the last observation, so a name changed in Azure DevOps after it can be left out of one update
and restored by a later one (source-read). Project members who do not want these emails can turn off the notification in
their Azure DevOps notification settings.

A limit of `omitUnchanged` that does not affect this chart: it has no effect on a field that `requestFieldMapping` or
`requestTransform` renames ([oasgen-provider#1347](https://github.com/krateo-platformops/oasgen-provider/issues/1347),
open). `TeamProject` declares neither.

### Fixed in 0.33.0: a failed TeamProject rename could create a second project

This matters if you use `TeamProject`, the one kind of this chart whose verbs declare `async`. The fix is in
oasgen-provider 1.21.0, which chart 0.33.0 requires. The upstream release notes say: "Pending async updates no longer
overwrite resource identity in status, preventing duplicate resource creation during failures"
([oasgen-provider#506](https://github.com/krateo-platformops/oasgen-provider/issues/506), pull request #1345).

Before 1.21.0, an update that Azure DevOps had accepted and not yet finished replaced the CR's status with the
description of the operation, so `status.id` was missing while it was pending. If the operation of a **rename** then
failed, the controller looked for the project by its new name, did not find it, and created a second project. The first
one stayed in Azure DevOps, unmanaged.

- Measured on a stub vendor with the published 1.18.0 and 1.20.0: a failed rename created a second project. A failed
  description edit did not (1.20.0). It was not observed against the real Azure DevOps.
- Other releases: the same update code is in the source of 0.54.0, 1.0.0 and 1.16.0; the others were not read.
- With 1.21.0, on a stub vendor, a failed update kept `status.id` and created nothing. The change was sent again, and a
  change that kept failing ended as `Ready=False`, reason `DriftNotConverging`. Successful updates against the real
  Azure DevOps kept `status.id` (449 samples, 0 missing).
- An upgrade does not undo a second project that already exists: look for it in Azure DevOps.

### Create-only fields (measured)

Some fields can be set only when the resource is created. Editing one on an existing resource does not change
Azure DevOps. The controller reports it instead.

**What happens (measured on oasgen-provider 1.17.0, chart 0.29.0, live regression 2026-12-20; the same result on
1.11.0 and 1.16.0 for the three fields marked below):**

- `Ready=False`, reason `SpecChangeOutsideCompareScope`, with the field named in the `Ready` message.
- No Event names the field (the controller log does).
- The value at Azure DevOps is unchanged (checked with a GET after the edit).

| Kind | Field | Behaviour on edit | How to change it |
|---|---|---|---|
| `TeamProject` | `capabilities` | Reported, not applied. Edit tested: Git to Tfvc; the project stayed Git. Same on 1.11.0, 1.16.0 and 1.17.0. | Create a new project with the new value. |
| `GitRepository` | `parentRepository` (a fork's parent) | Reported, not applied. The repository kept its original parent. First measured on 1.17.0. | Create a new fork with the new parent. |
| `PullRequest` | `sourceRefName` | Reported, not applied. Same on 1.11.0, 1.16.0 and 1.17.0. | Create a new pull request. |
| `PullRequest` | `targetRefName` | Reported, not applied. Same on 1.11.0, 1.16.0 and 1.17.0. | Create a new pull request. |

**Notes.**

- To bring the resource back to `Ready`, revert the spec edit. Reverting the edit is expected to clear the
  condition (not measured).
- For `GitRepository.parentRepository`, the drift report comes from the controller's digest of the applied spec,
  not from reading the value at Azure DevOps. Azure DevOps omits `parentRepository` from
  `GET git/repositories/{id}` unless the call adds `includeParent=true`; the chart's `get` verb does not send it,
  so the chart does not observe the parent. The unchanged parent was verified with a direct call that did send
  `includeParent=true`.

### Upgrading oasgen-provider to 1.11.0

Upgrade in the order the harness uses: `helm upgrade` `oasgen-provider-crds` to 1.11.0, then
`oasgen-provider` to 1.11.0. Chart 0.27.0 pins it.

Static evidence (chart as of main `ff63430`, rendered with `oasgen-render` from the 1.11.0 image by
digest `sha256:45178a3d…`, build stamp `1.11.0-a4f7b9b6…`, with 1.10.0 as the control on the same
chart; measured, no cluster involved):

- `hack/render-check.py` exits 0; 0 of 50 CRDs differ from the 1.10.0 render.
- Warnings are identical to 1.10.0, 62 in total: `FieldNotFound` 43, `FindByQueryParameterUnmapped` 9,
  `NoStatusSchema` 2, `ResponseHasNoProperties` 2, `ObserveAddressedByCreatePopulatedStatus` 6
  (`CheckTask`, `GitPush`, `PolicyBuildValidation`, `PolicyRequiredReviewers`, `PolicyStatus`,
  `Run`).
- The new detector `ObserveAddressedWithoutRecoveryRoute` has 0 findings on this chart. A planted
  positive control on the same image fires, so the 0 is a real 0.
- The `findby` audit finds 0 of 77 affected.

One text change can reach this chart: the controller's log and Warning Event for a failed
post-create status write on the six kinds in "Kinds that can leave an object behind in Azure
DevOps" (oasgen-provider issue 1203). See that section for both texts.

Live regression (kind cluster, Kubernetes 1.36, 2026-12-17; upgrade 1.8.3 to 1.11.0 on chart
0.27.0; Azure DevOps was the real service):

- **The upgrade.** `helm upgrade` of `oasgen-provider-crds`, then `oasgen-provider`, to 1.11.0
  regenerated all 25 RestDefinitions (`generatorBuild` `1.11.0-a4f7b9b6…` on 25 of 25; the provider
  restarted 0 times; the check-build found 0 failures). A `GitRepository` created on 1.8.3
  stayed `Ready` with the same id on 1.11.0 and its controller image became
  `rest-dynamic-controller:1.11.0`.
- **Suites.** 12 of 12 live suites ran: 194 checks, 0 failures. 0 status writes were refused in the
  25 controller logs (with a control that showed the counter can count), and 0 `UpdateBodyPruned` or
  `UpdateBodyObjectEmptied` Events or log lines.
- **Rollouts.** A change to only a Secret name in `rdc.resources` did not roll the controller (arm
  A, issue 588: revision unchanged on both passes, ConfigMap and image unchanged). Adding and then
  removing an `rdc.env` entry changed every ConfigMap and rolled 25 of 25 controllers on both flips
  (arm B).
- **Boot.** All 25 controllers logged the "Create-recovery grace period" line and a `Starting.` line,
  with a window of 0 s meaning the runtime default, and 0 restarts.
- **Failed post-create status write (oasgen-provider issue 1203, arm M7): passed, 5 of 5.** On
  `PolicyStatus`, 5 CRs lost a status-write race. Each showed the 1.11.0 Event text (0 showed the
  1.8.3 text), the ORPHANED controller log line, `Ready=False/NoIdentifierRecorded` with no
  `status.id`, and exactly 1 policy at Azure DevOps. The other five kinds without a recovery route were
  not run.
- **Create-only fields edited after creation (#91, arm M8).** On `TeamProject.capabilities`,
  `PullRequest.sourceRefName` and `PullRequest.targetRefName`, the edit is reported and not applied:
  `Ready=False`, reason `SpecChangeOutsideCompareScope`, the field named in the `Ready` message, and the
  value at Azure DevOps unchanged. The controller log named the field; no Event did.
  `GitRepository.parentRepository` was not measured on 1.11.0 (the arm's probe of the vendor value failed); it
  was measured on 1.17.0, see [Create-only fields (measured)](#create-only-fields-measured).
- **Same-name service connection ([unstructured-runtime#191](https://github.com/krateo-platformops/unstructured-runtime/issues/191)).** Azure DevOps refuses a second service connection with the
  same name (HTTP 409, `DuplicateServiceConnectionException`; the listing held 1 after the second
  POST). So a duplicate create after an interrupted create cannot produce two `ServiceEndpoint`
  objects of the same name.
- **`observedGeneration`: not measured.** The converged CRs carried it, but 0 CRs lived the 420 s
  after their last generation change that the lag check needs, so the lag and the never-closed check
  are unjudged. What this page says about it is read from the source.
- **Unpaged `findby` lists (oasgen-provider issue 1240).** See the known-issues entry in the
  [overview](./overview.md#known-upstream-dependencies). None of the 11 unpaged lists was measured
  to split, but their lists held only 0 to 10 items.
- **Not measured:** timing baselines (A1 to A9 and `rdc.resources` stay as measured on 1.8.3), the
  `PullRequest` `$skip` check (no formal verdict: its control was faulty), and the update-path prune
  events beyond the 0 seen.

Teardown was verified clean: no kind cluster, container or kubeconfig entry left, and nothing with
the run's prefixes left at Azure DevOps.

### Upgrading oasgen-provider to 1.8.3

Upgrade in the order the harness uses: `helm upgrade` `oasgen-provider-crds` to 1.8.3, then
`oasgen-provider` to 1.8.3. One visible change: `kubectl get rr` and `kubectl get rc` no longer
find the generated resources (oasgen-provider#1084; see the first section of the
[1.8.3 release notes](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.8.3)).
The categories on all 50 CRDs this chart generates change from `[<kind>, restresources, rr]` and
`[<kind>, restconfigs, rc]` to `[restresources, rdr]` and `[restconfigs, rdc]`. See the
[log](log.md).

### Upgrading oasgen-provider to 1.8.2

Upgrade in the order the harness uses: `helm upgrade` `oasgen-provider-crds` to 1.8.2, then
`oasgen-provider` to 1.8.2. Nothing changes for alerting. Two wording and event changes: a
successful update no longer adds a Normal `ResourceUpdated` event (oasgen-provider#1071; the
runtime's `UpdatedExternalResource` remains), and the first not-converged post-write confirmation
now reads "…this check is not counted; no drift check has been counted yet (0 of 5)"
(oasgen-provider#1067). The 1.8.1 to 1.8.2 upgrade was measured on chart 0.24.0 (run 109: live suites
12/12, 194 checks; `generatorBuild` `1.8.2-954ab2a9…` on 25 of 25); see the [log](log.md).

### Upgrading oasgen-provider to 1.8.1

Upgrade in the order the harness uses: `helm upgrade` `oasgen-provider-crds` to 1.8.1, then
`oasgen-provider` to 1.8.1. The 1.6.0 to 1.8.1 upgrade was measured on chart 0.23.0 (run 108: live
suites 12/12, 194 checks; `generatorBuild` `1.8.1-28b23023…` on 25 of 25). What to do and expect:

- **Switch alerts from `CreateOutcomeUnknown` to `CreateOutcomeUnanswerable`** for `CheckTask`,
  `GitPush`, `PolicyBuildValidation`, `PolicyRequiredReviewers`, `PolicyStatus` and `Run`. It is
  `Ready=False`, never escalates, and replaces `CreateOutcomeUnknown` on those kinds from 1.8.0.
  `findby` kinds keep `CreateOutcomeUnknown`, then `CreateOutcomeUnresolved` after 15 min.
- **`SpecChangeNoUpdateVerb` and `SpecChangeOutsideCompareScope`** (`Ready=False`, `Synced` stays
  `True`) mean a spec edit the kind cannot apply: no update verb is declared, or the field is outside
  the kind's `compareScope`. Nothing is sent to Azure DevOps (run d1055: 0 vendor updates). The
  remedy is to revert the edit (cleared in 7 s in run d1055), or to change the kind in the
  RestDefinition. On `Queue`, `spec.authorizePipelines` edited after creation is the measured case.
- **An edit dropped before the upgrade is not reported.** An edit made on 1.8.0 and then upgraded in
  place to 1.8.1 became the baseline silently (run a1055, 0 of 124 samples); reverting it afterwards
  did report `SpecChangeNoUpdateVerb` within 4 s.
- **`observedGeneration` lags `generation` while an edit is unapplied** (it stayed 1 at generation 2
  in run d1055, where 1.8.0 had stamped 2). Check `Ready`'s reason for `SpecChange*` before reading the lag as a stuck controller.
- Not measured on 1.8.1: `SpecChangeOutsideCompareScope` on an `updatable` kind (measured later, on
  1.11.0: see "Upgrading oasgen-provider to 1.11.0"), `DeleteNotDeclared`, and the
  `DriftNotConverging` event.


### Upgrading oasgen-provider to 1.6.0

Upgrade the `oasgen-provider-crds` chart first, then `oasgen-provider`, with a plain
`helm upgrade` (no `--reset-values`, or your `rdc.env` settings are dropped). Both steps were
measured on disposable GKE clusters with this chart's 25 kinds: 0.57.0 to 0.61.0, 0.61.0 to 0.62.0
(2026-11-12), 0.62.0 to 0.63.1 and 0.63.1 to 0.64.0 (2026-11-13), 0.64.0 to 0.65.0 and 0.65.0 to 0.66.0 (2026-11-14), 0.66.0 to 0.68.0, 0.66.0 to 0.69.0 and 0.69.0 to 0.71.0 (2026-11-15), 0.71.0 to 0.72.0 and 0.72.0 to 0.73.0 (2026-11-16), 0.73.0 to 0.74.0 and 0.73.0 to 0.76.0 in one step (2026-11-17), 0.76.0 to 0.84.0 in one step (2026-11-21), 0.84.0 to 0.85.2, 0.84.0 to 0.86.0, 0.86.0 to 0.87.0, 0.87.0 to 0.89.0 and 0.87.0 to 0.90.0 (2026-11-22), 0.90.0 to 0.91.1 (2026-11-23), and 0.91.1 to 0.94.0 and 0.91.1 to 0.96.0 in one step (2026-11-25), and 0.96.0 to 1.0.0 in one step (2026-11-28), and 1.0.0 to 1.1.0 twice (2026-11-29), and 1.1.0 to 1.3.0 in one step (2026-11-29/30).
Install oasgen-provider 1.6.0 first, then this chart (0.23.0). The 1.4.0 to 1.6.0 upgrade was measured on chart 0.22.0 (run 106); the 1.3.0 to 1.4.0 upgrade was measured on chart 0.21.0. This chart did not pin 1.5.x: the previous pin was 1.4.0, and 1.5.2 appears here only as the version of run cf1. This chart did not pin 1.2.0: the previous pin went from 1.1.0 straight to 1.3.0, and 1.2.0 was not measured end to end.
Larger jumps were not run on
their own. What to
expect:

- Every RestDefinition is regenerated (`status.generatorBuild` becomes `1.6.0-f1229ad8…`, stamped on 25 of 25 in run 106; it was `1.4.0-ca6f9031…` in run 105) with no
  reconciler error and no provider restart. The status-update conflict 0.57.0 logs once per
  RestDefinition after an upgrade (oasgen-provider#579) is gone.
- **Every generated controller rolls once**, because its image moves to the new
  rest-dynamic-controller. Their ConfigMaps do not change. Live CRs are unaffected: a
  `GitRepository` created before each upgrade stayed Ready with the same id.
- A change to the Secrets a kind's CRs reference no longer restarts its controller
  (oasgen-provider#588): the Deployment revision stays the same.
- An `rdc.env` change on the provider chart (adding or removing a key) rolls every generated
  controller exactly once (oasgen-provider#599, #595). It is eventually consistent: allow up to
  about five minutes, because each RestDefinition picks it up on its own 3-minute poll.
- A CR deleted before its id reaches status (oasgen-provider#593) is no longer orphaned silently.
  When the delete path cannot find the external object, it still releases the CR (holding it
  would make it undeletable), but emits an `OrphanedExternalResourcePossible` Warning Event naming
  the resource. Alert on that reason. `TeamProject` closes the remaining window itself (it lists
  projects with `stateFilter=all`): in the measured trials no project was orphaned at any delay.
- **New in 0.64.0:** the render service chart installed with the provider
  (`controller-render-service`) no longer accepts `resources.limits.memory`. Setting it fails with
  `additional properties 'memory' not allowed`; use `maxBodyMiB` instead (its default gives the same
  512Mi limit). This chart sets neither. 0.64.0's new `Ready=False` handling for kinds that cannot
  create does not apply here: all 25 kinds declare both a create and a get, checked on the live
  RestDefinitions after the upgrade.
- **Ready after a create: about 15 to 25 seconds from 0.99.0 (oasgen-provider#648: the delay fixed
  in 0.99.0; the upstream issue stays open on whether 15 s is the right hint for a create;
  measured on 1.1.0: 18 s, 3 of 3).** Up to 0.98.0, after a create or an update a CR reported `Ready=False`
  (`Creating` or `Updating`) until its controller's next poll, up to 3 minutes, even though Azure
  DevOps already had the change (measured on 0.76.0: 3 minutes after an update). Measured on a
  create in the same run: a new `GitRepository` reached `Ready=True` 18 seconds after creation, 3
  of 3 (its Azure DevOps id was set after 3 seconds); on 0.96.0, before the upgrade, the same
  create took 112, 180 and 180 seconds, because `Ready` waited for the next periodic resync.
  Expect `Ready` about 15 to 25 seconds after a create instead of up to 3 minutes; on 0.98.0 and
  earlier, allow 3 minutes.
- **New in 0.65.0: a rotated Secret value now reaches Azure DevOps** (oasgen-provider#598). Before,
  changing the value inside a Secret that a `ServiceEndpoint*` CR references changed nothing at the
  vendor until something else in the CR changed. Now the controller fingerprints the Secrets it
  resolves and issues one update when they change. The four `ServiceEndpoint*` CRDs gain
  `status.resolvedResolversDigest`, and their CRs report a `ResolverDigestRecorded` condition. On
  0.65.0 only, that condition disappears after a CR's first update and does not come back
  (oasgen-provider#668, fixed in 0.66.0 and measured: the condition stays through a rotation's update).
  Measured on Azure DevOps: recording the first digest issues no update; a rotation issues exactly
  one update, which Azure DevOps accepts, and no further one. Azure DevOps never returns secret
  values, so a test cannot read back the stored value itself. No other kind references a Secret.
- If you upgrade with regeneration turned off (`env.OASGEN_PROVIDER_REGENERATE_ON_UPGRADE=false` on
  the provider chart), the old CRDs drop the new status field. Those CRs report
  `ResolverDigestRecorded=False` (`DigestFieldAbsent`) and rotations are not detected, but nothing
  else changes: measured, the controller issued no update at all and wrote the CR once (the
  condition). Turn regeneration back on, or re-apply the RestDefinitions, to get detection.
- **oasgen-provider 1.22.0 changes how that detection works.** See
  [Secret rotation detection from oasgen-provider 1.22.0](#secret-rotation-detection-from-oasgen-provider-1220).
- **Do not use 0.66.0: upstream retracted it** (oasgen-provider#674: a kind that declares no
  `create` verb writes an annotation about five times a second, forever). This chart is not
  affected, because all 25 kinds declare `create` (checked on the live RestDefinitions), but chart
  0.7.0, which pinned it, is superseded. This repository's CI now refuses a pin on any version
  oasgen-provider lists as retracted.
- **Do not use 0.69.0 or 0.70.0: upstream retracted both** (in favour of 0.71.0) for the
  duplicate described below. Chart 0.8.0, which pinned 0.69.0, is superseded.
- **New in 0.68.0 to 0.71.0:**
  - A create that reached Azure DevOps but whose status write failed is no longer reported as a
    failed create and retried at once (oasgen-provider#676).
  - A kind that declares `get` but has no identifier recorded now reports `Ready=False`
    (`NoIdentifierRecorded`) instead of assuming it is up to date (oasgen-provider#682, #687).
    All 10 kinds here without a `findby` declare `get`, so all 10 are covered. In the live suites
    from 0.71.0 to 0.76.0, and on 0.84.0, 0.86.0, 0.87.0, 0.90.0, 0.91.1, 0.94.0 and 0.96.0, no CR reached that state, or the
    old "assumed up to date" one (between 451 and 479 sampled `Ready` conditions per run up to 0.76.0,
    1293 across the two 0.84.0 runs, 779 on 0.86.0, 757 across the two 0.87.0 runs, 756 on 0.90.0, 744 on 0.91.1, 715 on 0.94.0 and 718 on 0.96.0,
    every one with a reason).
- **Fixed in 0.71.0, measured: another writer on the CR during its create no longer duplicates
  the Azure DevOps object** (oasgen-provider#692; fixed by #693 in 0.70.0 and #697 in 0.71.0).
  On 0.69.0, when a second field manager (a GitOps partial apply, or a controller adding labels)
  updated a CR of a kind without a `findby` while it was being created, the status write that
  records the new id could lose, and the controller created again: 5 of 5 forced trials on
  `PolicyStatus` left 2 or 3 policies for one CR. From 0.71.0 to 0.76.0 the same forced race
  fired in 35 of 35 trials (15 on 0.71.0, then 5 each on 0.72.0, 0.73.0, 0.74.0 and 0.76.0) and
  **duplicated in none**: Azure DevOps held exactly one policy per CR every time.
- **New in 0.72.0: `excludedSpecFields` can be edited** (oasgen-provider#666). An edit re-renders
  the CRD on the next poll, so it changes the schema on every live cluster; see
  [configuration](configuration.md) before changing one. This chart's lists are unchanged.
- **New in 0.73.0:** a `Ready=True` that was assumed rather than observed now carries reason
  `AssumedUpToDate` instead of `Available` on the no-`findby` path (oasgen-provider#709). The path
  that assumes because a response had no body still reports `Available` and says so only in its
  message, so match both when you alert. The live suites on 0.73.0 found 0 CRs in either form. The
  paginated `findby` walk was rebuilt (#710); the four kinds here that page (`TeamProject`,
  `Environment`, `Group`, `Pipeline`) passed their live suites, which only exercise a single page.
  A separate run forced one project per page on `TeamProject` (a test-only `$top=1` on its
  `findby`, 6 projects): adopting the project on page 1 cost 1 list request and the one on page 2
  cost 2, so the walk stops on the matching page and keeps its query on later pages. Not measured:
  a walk that finds nothing, and pages beyond 2.
- **Skip oasgen-provider 0.85.0 and 0.85.1; both are retracted upstream, and both create no
  generated controller at all.** Measured here on 0.85.0, an upgrade from 0.76.0: every
  RestDefinition failed with `failed to decode object: yaml: … did not find expected key`, because
  its controller template nests the new `health` port one level too deep. 0.85.1 fixes that, but
  renders `livenessProbe: {}`, which the Kubernetes API server refuses ("must specify a handler
  type"), as measured with a server-side dry run on Kubernetes 1.36. Wait for a release this chart
  pins.
- **Do not set `rdc.metrics.port` on oasgen-provider 0.81.0 to 0.85.1** (oasgen-provider#856). Any
  non-zero value renders a controller template that does not parse, so no controller is created.
  Measured by rendering the 0.84.0 chart with `--set rdc.metrics.port=8080`. At the default of 0 the
  block is not rendered and 0.84.0 works. On 0.80.0 and earlier the chart refuses the value. On
  0.86.0 and later the same render parses, with the `metrics` port alongside `http` and `health`.
- **New in 1.6.0 (1.4.0 to 1.6.0, chart 0.23.0; the upgrade run was on chart 0.22.0):** 1.6.0 is
  oasgen-provider#1031 (`conflictNotCreated`) and #1030 (the corrected `ExistenceAnswerable`
  message). It changes no event counts. Measured in run 106 on a disposable GKE cluster, 2026-11-30/12-01,
  released artifacts only. Image indexes: oasgen-provider `sha256:7e3df796…`, rest-dynamic-controller
  `sha256:5f634928…`.
  - **Upgrade:** live suites 12/12, 194 checks. `generatorBuild` `1.6.0-f1229ad8…` on 25 of 25.
  - **`Starting.` line:** `createOutcomeUnresolvedAfter=0` on 25 of 25 controllers, 0 restarts.
  - **Events:** #972 prune events 0; `observedGeneration` PASS; 1599 distinct Events;
    `UnmodelledKeysPresent` 20; `UnmodelledKeysReplayed` 0; clamp marker `[truncated` 0.
  - **What the chart changes on 1.6.0** (run cb1, a live install of this chart on 1.6.0): 25 of 25
    RestDefinitions Ready. Read back from the live objects: the `Feed` create verb's
    `conflictNotCreated` equals `[{path: .typeKey, equals: [FeedNotReleasedException]}]`, and
    `identifierComparison: caseFold` is on the 3 `findby` verbs (`GitRepository`, `Environment`,
    `Feed`). Exactly 1 and 3 holders across the 25 RestDefinitions.
  - **Two behaviour changes, each its own section:**
    [a Feed re-applied while its name is reserved](#fixed-in-0230-a-feed-re-applied-while-its-name-is-reserved-completes-by-itself)
    (`conflictNotCreated`; the remaining step is purging the old feed) and
    [caseFold](#fixed-in-0230-casefold-adopts-a-case-variant-name) (adopt instead of strand; the
    fold postpones the rename, it does not prevent it).
  - **Lost create response on `Run`** (lr106 and lr106b, 1.6.0): 16 trials, 5 with the POST cut, 0
    re-fired, every trial exactly 1 run, 5 of 5 cleared by writing `status.id`. `Run` CRs stay at
    `CreateOutcomeUnknown` with "never will" and do not escalate; that is by design per the
    maintainers.
  - **Still open:** the [network-error known issue](#known-issue-a-create-interrupted-by-a-network-error-can-leave-a-cr-stuck)
    (#901) and [unstructured-runtime#149](#known-issue-unstructured-runtime149-drift-found-when-a-cr-is-adopted-or-recovered-is-applied-on-the-next-resync):
    neither was re-run on 1.6.0 here.
- **New in 1.4.0 (1.3.0 to 1.4.0, chart 0.22.0; the upgrade run was on chart 0.21.0):** oasgen-provider
  1.4.0 is RDC-only: it moves the rest-dynamic-controller to unstructured-runtime v1.38.1 and adds
  oasgen-provider#1005 (an Event clamp), #1009 and #1010. Measured in run 105 on a disposable GKE
  cluster on 2026-11-30, upgrading from 1.3.0 on chart 0.21.0.
  - **Upgrade:** live suites 12/12, 194 checks.
  - **New on the `Starting.` line:** every controller prints `createOutcomeUnresolvedAfter=0`. 0
    means the runtime default of 15m applies; this chart sets no value.
  - **Prune Events:** 0 `UpdateBodyPruned` or `UpdateBodyObjectEmptied` announcements; 0 #972 prune
    events.
  - **`UnmodelledKeysPresent`:** 20 announcements, each with its Event, and no re-announce on the
    carried-over CR. `UnmodelledKeysReplayed`: 0, because no kind in this chart declares
    update-verb `partialFields`.
  - **Event clamp:** the `[truncated` marker appeared 0 times over 1612 distinct Events.
  - **`observedGeneration`:** PASS.
  - Lost create response on `Run` (lr105, its own cluster after run 105, oasgen-provider 1.4.0): 6 of 8 trials had a POST time out, 0 re-fired, and every trial left exactly 1 run. The 6 triggered CRs stayed at `Ready=False/CreateOutcomeUnknown` (Synced: "…and never will…") and did not escalate: 28.5 to 36 min after `krateo.io/external-create-pending`, with the default bound, none showed `CreateOutcomeUnresolved` and the controller logged no escalation. Writing `status.id` cleared 6 of 6 (`Ready=True` after 2m52s to 2m57s, 0 more runs). Same shape as lr104 on 1.3.0.
  - **New in 1.4.0, a CR stranded at `CreateOutcomeUnknown` (measured on 1.4.0, runs s140a and
    s140d):**
    - After the 15m bound a `GitRepository` (a kind with a `findby`) escalates. Measured 105 s after `pendingSince` plus the bound,
      within one 180 s resync. It moves to `Ready=False/CreateOutcomeUnresolved`, gets a Warning event, and stayed there for the 300 s observed.
    - **Not on `Run`:** the escalation was measured on `GitRepository`, a kind with a `findby`. On `Run`, whose existence check can never answer, 6 of 6 CRs stuck by a lost create response stayed at `CreateOutcomeUnknown` for 28.5 to 36 min with no escalation (lr105). This is by design, not a missing escalation: according to the controller's source (the oasgen-provider maintainers' reading of unstructured-runtime v1.38.1), a CR whose existence check can never answer keeps `CreateOutcomeUnknown` with "never will", the stronger statement, and is never moved to the time-bounded `CreateOutcomeUnresolved`. Recover them by writing `status.id`, as before.
    - Deleting a stranded CR gives `Ready=False/DeletionWaitsOnCreateOutcome` within about 6 s, with
      a log line and a Warning event. The finalizer is held, and the deleting arm has no time bound:
      it held for 300 s with the vendor object unchanged.
    - Removing the `krateo.io/external-create-pending` annotation while the CR is deleting released
      it in 1 s and kept the vendor object.
    - Inside a core-provider composition (core-provider 2.13.148): the parent read as failed while
      the child was stuck. Deleting the parent showed `Ready=False/Deleting` with "waiting for N
      managed child(ren)…". After the 5m grace the parent emitted `ChildTeardownAbandoned` and was
      gone, and the child stayed held.
  - **Known issue:** [a CR adopted or recovered with drift is updated on the next resync](#known-issue-unstructured-runtime149-drift-found-when-a-cr-is-adopted-or-recovered-is-applied-on-the-next-resync).
- **New in 1.3.0 (1.1.0 to 1.3.0 in one step, chart 0.21.0; 1.2.0 was not pinned):** measured on a
  disposable GKE cluster on 2026-11-29/30, upgrading from 1.1.0 on chart 0.20.0, with released images
  only.
  - **Upgrade:** `status.generatorBuild` is `1.3.0-45407236` on 25 of 25 RestDefinitions, 0
    `Updated RestDefinition` after the build check, 0 provider restarts, 0 check-digest failures.
    Live suites 12/12, 194 checks, 0 failures. 0 refused status writes in 25 of 25 controller logs.
  - **New startup line (from 1.2.0):** every controller logs one `Create-recovery grace period` line
    with `window=0s` and `zeroMeansRuntimeDefault=true`, seen in 25 of 25 logs. Its `Starting.` line
    carries resyncInterval 3m, minErrorRetryInterval 1s, maxErrorRetryInterval 90s, maxErrorRetry 5.
    This chart sets no grace-period value, so the runtime default applies.
  - **New in 1.3.0: `status.observedGeneration`.** It is written on the CR once an observe finds it
    up to date, so `observedGeneration == metadata.generation` means the controller has seen the
    latest spec. It is absent on a CR that has never converged (for example `Ready=False` since
    creation); that absence is correct, not a bug. It was present on every one of the 16 kinds that
    had a converged CR in the suites. Whether it catches up within two resyncs of a spec change could
    be judged on only 2 CRs (`GitPush`), the only ones that lived that long after their last spec
    change; it did on both.
  - **Update-path prune Events (#972):** 0 `UpdateBodyPruned` or `UpdateBodyObjectEmptied` Events
    and 0 log lines over the suites (control OK, 1606 distinct Events read).
  - **`UnmodelledKeysPresent` Warning:** 20 announcements, each with its Event, on the same 12 CRs as
    on 1.1.0. 0 Events were rejected by the API server.
  - **Unchanged from 1.1.0 (measured on 1.3.0):** a stranded `GitPush` (#119) deletes in 1 s and
    writes nothing; `PolicyBuildValidation` `validDuration` 720 and 90.5 show no drift over 400 s
    (#922); a new `GitRepository` Ready median 18 s, max 19 s, n=3 (#648); `ExistenceAnswerable`
    flags exactly `CheckTask`, `GitPush`, `PolicyBuildValidation`, `PolicyRequiredReviewers`,
    `PolicyStatus` and `Run` (#867); the `Group` findby guard blocks two or more matches (#789); a
    refused `GitRepository` create reaches `CreateRefusedPersistently` (#846) and a controller kill
    during it recovers (4 of 4 trials); 2 replicas: 25 of 25 steady, both Ready (#843); the
    lost-create-response arm on `Run`: 6 of 8 trials had a POST time out, 0 creates re-fired, 6 of 6
    remedied by patching `status.id` (table below).
  - **Still open:** the [network-error known issue](#known-issue-a-create-interrupted-by-a-network-error-can-leave-a-cr-stuck)
    (#901); the case-only `GitRepository` name issue was not re-measured on 1.3.0.
- **New in 1.1.0 (1.0.0 to 1.1.0, chart 0.20.0):** measured on disposable GKE clusters on
  2026-11-29 (runs 102 and 103b, upgrading on chart 0.19.0), with released artifacts only (every
  teardown verified clean).
  - **Upgrade (run 102):** all 25 RestDefinitions regenerated (`status.generatorBuild` becomes
    `1.1.0-b932c9bd`). Live suites 12/12, 194 checks, 0 refused status writes.
  - **Two new Events on the update path (oasgen-provider#972): `UpdateBodyPruned` and
    `UpdateBodyObjectEmptied`.** An operator may see them on an update that drops fields from the
    request body. This chart measured none: with an event watch over the whole suite phase (run
    103b, 12/12, 194 checks), 0 were announced and 0 emitted across 25 of 25 controller logs, and no
    Event was rejected. A static census of the chart on 1.1.0 found 21 of 25 kinds with an update
    verb and 0 fields pruned or emptied on any of them, so the recursive update-body prune
    (#963, kept in 1.1.0) drops nothing from this chart's updates.
  - **Do not install oasgen-provider 1.0.1:** it is retracted upstream.
  - **`Ready` after a create:** a new `GitRepository` was Ready in 18 s, 3 of 3, on both 1.0.0 and
    1.1.0 (#648, see above).
  - **Controller readiness with 2 replicas (#843, run 103b):** 25 of 25 steady, 0 of 800 samples
    unreachable.
  - **Unchanged from 1.0.0:** a refused create and a controller restart (P846/P846R, 4 of 4
    recovered); a `GitPush` whose existence check can never answer (P119), whose plain delete
    completes in 1 s; a fractional `validDuration` with no drift over 400 s (#927); two `Group`s
    with one `displayName` are refused, not adopted (P789).
  - **Still open:** the [network-error known issue](#known-issue-a-create-interrupted-by-a-network-error-can-leave-a-cr-stuck)
    (#901); this chart has not yet measured a stuck CR of a kind with a `findby` on 1.1.0.
- **New in 0.97.0 to 1.0.0 (this chart went from 0.96.0 to 1.0.0 in one step; 0.97.0, 0.98.0 and
  0.99.0 were tested but not pinned):** measured on a disposable GKE cluster on 2026-11-28, with
  released artifacts only (teardown verified clean).
  - **`Ready` arrives about 18 seconds after a create** (#648, in 0.99.0; see above).
  - **Upgrade:** all 25 RestDefinitions regenerated; a `GitRepository` carried across kept its
    Azure DevOps id. Live suites 12/12, 194 checks, 0 failed. The API server refused 0 status
    writes, read from all 25 controller logs.
  - **`PolicyBuildValidation`'s `validDuration`** (#922, #927): a `90.5` and a `720` stayed
    `Ready` with no drift over 400 seconds.
  - **Fixed in 0.98.0:** [the existence check before a refused create is retried](#fixed-in-0980-a-refused-create-is-checked-for-an-existing-object-before-it-is-retried) (#919,
    unstructured-runtime v1.34.0).
  - **Still open:** the [network-error known issue](#known-issue-a-create-interrupted-by-a-network-error-can-leave-a-cr-stuck)
    (#901, planned for oasgen-provider 1.1.0); a CR stuck there emits no Warning event (#967).
  - **Debug logging (0.97.0, #943):** the oasgen-provider manager logs at debug level only when
    `OASGEN_PROVIDER_DEBUG` is set; the default is off. The generated controllers' debug switch is
    unchanged (`REST_CONTROLLER_DEBUG`).
  - **Unchanged on 1.0.0:** the controller-restart trials recovered 4 of 4, with a passing
    control; two replicas per controller (25 of 25 steady, 0 of 800 readiness samples
    unreachable); a stranded `GitPush` deletes with a plain delete; a refused create reaches
    `CreateRefusedPersistently` (all 4 checks); the manual remedy for a stuck CR; a duplicate
    `findby` match is still refused.
  - **Do not install oasgen-provider 1.0.1: it was retracted upstream (use 1.0.0).** Its recursive
    prune of the update request body (#963) silently stops sending a nested field that the update
    schema omits.
- **New in 0.92.0 to 0.96.0 (this chart went from 0.91.1 to 0.96.0 in one step):**
  - **`PolicyBuildValidation`'s `spec.settings.validDuration` is a `number`, not an `integer`**
    (oasgen-provider#922): the only one of the 1587 generated fields whose type changed. A fraction
    such as `90.5`, which 0.91.1 refuses at apply, is accepted and converges from 0.94.0 (#927):
    measured `Ready=True`, Azure DevOps holding `90.5`, and the policy's revision unchanged over 400
    s. **Do not run 0.92.0 or 0.93.0 with a fraction there**: they accept it, read it back as
    `90`, update the policy on each of the next four resyncs, then report `DriftNotConverging` and
    stop updating (measured on both). Whole numbers behave as before.
  - The status-write path changed with that fix: a fractional value from Azure DevOps now reaches
    `status` as a number. This chart's 48 integer status fields are ids, revisions, versions and
    generations, and over the 12 live suites on 0.94.0 and 0.96.0 the API server refused 0 status
    writes.
  - **RestDefinition conditions** (0.95.0, provider-runtime v1.21.1): `ManagementPolicyValid` is
    gone. An invalid `krateo.io/management-policy` annotation on a RestDefinition is now reported
    as `Synced=False/ManagementPolicyInvalid` on the RestDefinition itself. This chart's
    RestDefinitions carry no annotations; measured on 0.96.0, all 25 were `Ready=True` and
    `Synced=True`, with `Ready`, `Synced` and `ExistenceAnswerable` as their only conditions.
  - A `statusSchema` on a create, update or delete reference is now refused at apply
    (oasgen-provider#925); it used to be ignored. This chart sets none, and all 25 RestDefinitions
    applied.
  - `CreateRefusedPersistently` survives a failed read ([fixed in 0.96.0](#fixed-in-0960-one-failed-read-no-longer-restarts-the-hour-before-createrefusedpersistently)).
  - A drift report now names the type of each value in the controller's debug log (#928), and an
    empty object the API returns for a declared-empty field no longer counts as drift (#926). Not
    measured here beyond the logs.
  - **Still present then:** the [network-error known issue](#known-issue-a-create-interrupted-by-a-network-error-can-leave-a-cr-stuck)
    (measured on 0.96.0) and the refused-create retry (since
    [fixed in 0.98.0](#fixed-in-0980-a-refused-create-is-checked-for-an-existing-object-before-it-is-retried)).
- **New in 0.91.1 (this chart went from 0.90.0 to 0.91.1; 0.91.0 is retracted, skip it):**
  - The message of a create whose outcome is unknown now says that removing
    `krateo.io/external-create-pending` enqueues a create immediately, so removing it while the
    object exists creates a duplicate, and to verify first that the object does NOT exist
    (oasgen-provider#674). Measured on a `GitRepository` in that state.
  - A response body that is not JSON is now reported with the `Content-Type` the server sent
    (oasgen-provider#895). Not measured here.
  - `requirePresentFields` (oasgen-provider#903, #911) is opt-in, and typed status fields for
    delegated observes (#905) need one; this chart's RestDefinitions use neither.
  - **See the [known issue](#known-issue-a-create-interrupted-by-a-network-error-can-leave-a-cr-stuck)**:
    it is present in this release too.
- **New in 0.88.0 to 0.90.0 (this chart went from 0.87.0 to 0.90.0 in one step):**
  - **Every request now sends an `Accept` header** (oasgen-provider#892), derived from the JSON
    type the operation declares for its success response. For this chart that is
    `application/json` on all 108 operations (the 18 with no response body fall back to the same
    value), counted from the chart's OpenAPI documents. The 12 live suites passed on 0.90.0 (194
    checks).
  - A RestDefinition annotated `krateo.io/deletion-policy=orphan` now keeps its generated CRD when
    it is deleted (oasgen-provider#891). This chart sets no such annotation; not measured here.
  - 0.88.0 and 0.89.0 only tighten RestDefinition validation: a path parameter counts as resolved
    from the spec only by a scalar property (#883), and a rule for delegated observes (#887) that
    this chart's RestDefinitions do not use. All 25 regenerated and became Ready on 0.89.0 and 0.90.0,
    and `ExistenceAnswerable=False` is on the same six kinds. This chart did not release a pin on
    0.88.0 or 0.89.0.
  - **See the [known issue](#known-issue-a-create-interrupted-by-a-network-error-can-leave-a-cr-stuck)**:
    it is present in this release, as in every release since chart 0.12.0.
- **New in 0.87.0 (this chart went from 0.86.0 to 0.87.0 in one step):**
  - **A create Azure DevOps keeps refusing is now reported on the CR.** After the refusal (status
    400, 401, 404 or 422) has outlasted an hour, `Ready` changes from `Creating` to
    `CreateRefusedPersistently`, and its message gives the elapsed time and the last status. Measured:
    a `GitRepository` whose name Azure DevOps refused with 400 read
    `Ready=False/CreateRefusedPersistently` "(last status 400)" when checked after 188 minutes,
    with exactly one `Ready` condition and its original `lastTransitionTime`. On 0.91.1, sampled
    every 15 seconds, the reason arrived 1 h 1 min after the first refusal. Up to 0.95.0, one failed
    read of the resource restarted that hour ([fixed in 0.96.0](#fixed-in-0960-one-failed-read-no-longer-restarts-the-hour-before-createrefusedpersistently)).
    The controller keeps retrying on
    every resync; the message says so. On 0.85.0 to 0.86.0 the reason never appeared (measured on
    0.85.2 and 0.86.0), so alert on it from 0.87.0 on. A network error during one of those retries
    can move the CR to `CreateOutcomeUnknown` instead, where it stays (measured on 0.89.0 and
    0.90.0, and on 0.91.1 on a retry seconds after the first refusal; see the known issue).
  - **Azure DevOps's explanation of a refusal is in the controller log, not on the CR.** The
    message carries only the status code; the response body is deliberately kept off the resource,
    because it is untrusted text of unknown size. The controller logs it at info level as
    "Vendor rejected the request…" with the field `vendorResponse`. Look there when a refusal needs
    explaining:
    `kubectl -n krateo-system logs deploy/ado-<kind>-controller | grep vendorResponse`. Captured live
    on 0.90.0: for a repository name Azure DevOps refused, `vendorResponse` held its `TF401025` error
    body.
  - A stranded CR's plain `kubectl delete` stayed immediate: 0 s on 0.87.0, 1 s on 0.86.0.
  - `ExistenceAnswerable=False` now also considers whether the id can come from the spec (#880).
    Measured: none of the six kinds has a top-level spec field with its id's name, so the same six
    are flagged, and no other kind.
- **New in 0.85.2 and 0.86.0:**
  - **A stranded CR can now be deleted with a plain `kubectl delete` (0.86.0).** Measured with the `GitPush`
    case below, the same day on both versions: on 0.84.0 the delete was still waiting after 300 s
    and completed at once after `krateo.io/deletion-policy=orphan`; on 0.86.0 it completed in 1 s.
    The CR is released and whatever exists in Azure DevOps is kept, with the Warning Event
    `ExternalResourceKeptExistenceUnanswerable`. The `Synced` message now says the outcome "never
    will" be known, and tells you to check Azure DevOps by hand.
  - **Each of the six kinds that can strand now says so on its RestDefinition** (0.86.0): the
    condition `ExistenceAnswerable=False`, reason `ExistenceUnanswerable`, naming the parameter and
    the status field it comes from. Measured: exactly `CheckTask`, `GitPush`,
    `PolicyBuildValidation`, `PolicyRequiredReviewers`, `PolicyStatus` and `Run`, and no other kind.
  - Generated controllers serve a readiness check on `:8081/readyz`, wired as a readiness probe by
    default. With `rdc.replicaCount=2` both replicas of all 25 controllers stayed `Ready` for the
    8 minutes sampled; a replica waiting for its peer's Lease is Ready by design.
- **New in 0.77.0 to 0.84.0 (this chart went from 0.76.0 to 0.84.0 in one step):**
  - **`findby` now refuses two or more matches instead of adopting the first** (oasgen-provider#789,
    from 0.83.0). Measured on `Group` without `spec.scopeDescriptor` (its `findby` then searches
    the whole organization by `displayName`), with two same-named groups in two projects:
    - on 0.76.0, in two runs, the CR adopted one of them (a different one each run) and reported
      `Ready=True`; deleting the CR then **deleted that group**, which it never created;
    - on 0.84.0 the CR stopped at `Ready=Unknown/ObserveFailed` with "findby matched 2 or more
      items on the declared identifiers", and deleting it deleted neither group.

    Up to 0.82.0 the same applies to every kind with a `findby`, whenever more than one Azure
    DevOps object matches its identifiers. **Still open in every version (oasgen-provider#790):**
    the refusal is applied page by page, so two matches on different pages of a paginated list
    are not detected and the first is adopted. That case could not be built here: this
    organization's group list is one page and the endpoint ignores a page size. Give `Group` a
    `spec.scopeDescriptor` so its search stays inside one scope.
  - The Warning Event reason `UnmodelledKeysWouldBeRemoved` is renamed `UnmodelledKeysPresent`
    (0.79.0), and its message no longer predicts that Azure DevOps deletes the keys. Update any
    alert keyed on the old name. Measured on 0.84.0: the same 10 kinds warn under the new name, and
    the old name appears 0 times. The table below still applies.
  - **A kind with no `findby` can be stranded at `CreateOutcomeUnknown` by a refusal outside
    400, 401, 404 and 422.** Measured on 0.84.0 with `GitPush`: a push Azure DevOps rejected with
    409 Conflict (nothing was written) was classified as possibly committed. The kind cannot check
    existence, so the CR stayed at `Ready=False/CreateOutcomeUnknown` for the rest of the run.
    **A stranded CR does not clear by itself, on 0.84.0 or 0.86.0.** Six kinds are exposed: `GitPush`,
    `PolicyStatus`, `PolicyBuildValidation`, `PolicyRequiredReviewers`, `Run` and `CheckTask`. Their
    `get` is addressed by an id that exists only in status, so the existence check falls back to a
    `findby` the kind does not declare (oasgen-provider `exists.go`). Four other kinds also
    lack a `findby` (`FeedPermission`, `GroupMembership`, `PipelinePermission`,
    `RepositoryPermission`), but their `get` is addressed from the spec, so the check uses it and
    the marker resolves: an absent object or a network failure is an answer there. What to do for
    a stranded CR, depending on what Azure DevOps holds:
    - **The object exists:** write its id into the status field the kind's `get` reads (the remedy
      measured above for `Run`). Do not remove the pending annotation: that sends the create again.
    - **The object does not exist:** remove the annotation, so the controller creates it:
      `kubectl annotate <kind> <name> krateo.io/external-create-pending-`. Upstream measured the
      create then completing; this chart did not.
    - **To remove the CR instead:** from 0.86.0 a plain `kubectl delete` releases it (measured on
      0.86.0 and 0.87.0, see above). On 0.84.0 it waits indefinitely, because the delete path asks the same unanswerable
      existence question first: set the orphan policy first, then delete:
      `kubectl annotate <kind> <name> krateo.io/deletion-policy=orphan` (measured twice on 0.84.0).
      Either way, anything that exists in Azure DevOps is left there.
  - The provider runs with leader election on by default (0.81.0). The chart's
    `rdc.autoscaling` values are removed (0.84.0), and `serviceAccount.create=false` without a
    `serviceAccount.name` now refuses to render (0.82.0). This chart's install sets none of these.
- **New in 0.74.0:**
  - The controller's request timeout can be set with `rdc.env.REST_CONTROLLER_REQUEST_TIMEOUT`
    (default 30s, oasgen-provider#727).
  - A Warning Event `UnmodelledKeysWouldBeRemoved` reports keys Azure DevOps holds that a CR does not
    express (#725). The live suites on 0.74.0 and 0.76.0 raised 20 of them, on 10 kinds. Nothing
    failed. The warning says an update "would DELETE" those keys, but it cannot know whether a given
    Azure DevOps endpoint deletes an omitted key or keeps it (oasgen-provider#757). This was measured
    against Azure DevOps directly on seven of the kinds. Each author-set key was first set to a non-default value,
    then the object was sent an update shaped like the controller's that left the key out, using the
    chart's own update verb. A field the CR does set was changed in the same update, to prove the
    update applied:

    | Kind | Key the update left out | Result | What to do |
    |---|---|---|---|
    | `PolicyStatus`, `PolicyBuildValidation`, `PolicyRequiredReviewers` | `type.displayName`, `type.url` | kept | ignore |
    | `CheckApproval` | `resource.name` | kept | ignore |
    | `Pipeline` | `repository.name`, `repository.url` | kept | ignore |
    | `PipelinePermission` | `allPipelines.authorizedBy`, `allPipelines.authorizedOn` | kept (both values identical after the update) | ignore |
    | `PolicyRequiredReviewers` | `settings.creatorVoteCounts` | kept (`true` stayed `true`) | ignore |
    | `PolicyBuildValidation` | `settings.manualQueueOnly` | **reset** (`true` became `false`) | set it in the CR |
    | `PolicyRequiredReviewers` | `settings.minimumApproverCount` | **reset** (`2` became `1`) | set it in the CR |
    | `CheckApproval` | `settings.blockedApprovers` | **reset** (one approver became none) | set it in the CR |
    | `Pipeline` | `repository.checkoutSubmodules` | **reset** (`true` became `false`) | set it in the CR |
    | `Pipeline` | `repository.clean` | **reset** (`"true"` became unset) | set it in the CR |
    | `ServiceEndpointServicePrincipal` | `data.identityType` | not removed (`AppRegistrationManual` stayed). Azure DevOps assigns this value, so it could not be set to a non-default first: a reset to its default would look the same | probably ignore; not proven safe |

    So every key Azure DevOps fills in itself was kept, and five of the six settings an author would
    set were reset to their defaults (`creatorVoteCounts` was the exception, so there is no rule that
    predicts which settings survive). A "reset" key matters only if its value was set outside the CR, for
    example in the Azure DevOps UI: the next update the controller sends puts it back to the default.
    Setting the key in the CR avoids that.

    **Not measured:** `CheckExclusiveLock`, `CheckRequiredTemplate` and `CheckTask` warn only on `resource.name`. They use
    the same endpoint as `CheckApproval`, where it was kept, but were not measured themselves.
  - The provider gains a ClusterRole for its status backfill. On an upgrade into 0.74.0 or later its
    first pass can log a short-lived permission Warning per kind. The live runs did not capture
    those events, so they are not counted here.
- **Known issue from 0.71.0, measured through 0.76.0 (the race was not re-run on 0.84.0): a CR that loses that race is left without an
  id and needs a human.** The controller refuses to create again, which is what prevents the duplicate, but it
  cannot find the object it made either: the kind has no `findby` to look it up, and its `get` is
  addressed by the id that was never recorded. The object exists once in Azure DevOps and the CR
  does not reference it. The 35 forced trials ended in one of two states:
  - **33 of 35: `Ready=False` with reason `NoIdentifierRecorded`**, and `Synced=False` whose
    message says the external resource "MAY EXIST and be unreferenced".
  - **2 of 35 (one on 0.71.0, one on 0.73.0): stuck waiting on the create's outcome, indefinitely.**
    `Synced=False` has a message starting `cannot determine creation result - remove the
    krateo.io/external-create-pending annotation if it is safe to proceed`. Up to 0.75.0, `Ready`
    reads `False` with reason `Creating` and no message, so only the `Synced` message tells it
    apart from an ordinary create. From 0.76.0 it has its own reason, `Ready=False` with
    `CreateOutcomeUnknown` (unstructured-runtime#93): a CR put into this state by hand on 0.76.0
    showed that reason.
  - **Do not delete the CR** to clear either state, because that orphans the object. **Do not
    remove the annotation by hand** either, despite what that message says.
  - **Remedy, for both states: write the object's id into the field the kind's `get` reads.**
    Find the object in Azure DevOps, then, for example:
    `kubectl patch policystatus <name> --subresource=status --type=merge -p '{"status":{"id":<id>}}'`.
    `status.id` is an integer, so do not quote it. Write only that one field; the next observe
    reads the object and fills in the rest. **Measured on 0.72.0** (2026-11-16, `PolicyStatus`):
    3 CRs in the `NoIdentifierRecorded` state, and 1 put into the stuck state by hand, each reached
    `Ready=True` within one poll (about 3 minutes) with the same id. Azure DevOps still held one
    policy per CR, and nothing created another. For the stuck CR the runtime set the
    create-succeeded annotation again itself, so the annotation never needs touching. An untouched
    control CR stayed `NoIdentifierRecorded` over the same window. **Measured again on 0.73.0,
    0.74.0 and 0.76.0**, including on a CR that reached the stuck state by itself in the race (on
    0.73.0): every patched CR converged with no new create, and the control held each time.
  - **Exposure: 6 kinds**, those whose `get` is addressed by a field the create response fills in:
    `status.id` on `PolicyStatus`, `PolicyBuildValidation`, `PolicyRequiredReviewers`, `CheckTask`
    and `Run`, and `status.pushId` on `GitPush`. The other 4 kinds without a `findby`
    (`FeedPermission`, `GroupMembership`, `PipelinePermission`, `RepositoryPermission`) build their
    `get` from `spec`, so they are always addressable and cannot reach this state (the RestDefinitions
    here, with oasgen-provider's reading of the source). The race was forced on `PolicyStatus` only.
  - **Avoid it:** do not let other field managers touch CRs of those 6 kinds until they report an
    id in `status`.
  - **Detect it:** a Warning Event with reason `ResourceCreated` whose message says the status
    "could not be written" marks every CR that lost the race. Then look for either state above.
- **Fixed in 0.76.0, measured: a create whose response is lost is no longer sent again**
  (oasgen-provider#747). Up to 0.75.0, if Azure DevOps committed a create but the response never
  reached the controller (a network failure, or a request slower than its timeout), the controller
  recorded the create as failed and sent the same POST again. On kinds where Azure DevOps accepts an
  identical create (`Run`, `PolicyStatus`, `CheckTask`, measured), that left extra objects, and the CR
  tracked only the last.
  - **Measured on `Run`** (2026-11-16, 2026-11-21 for 0.84.0, 2026-11-22 for 0.86.0 and 0.87.0, 2026-11-23 for 0.90.0, 2026-11-24 for 0.91.1, 2026-11-26 for 0.96.0, 2026-11-28 for 1.0.0, 2026-11-29 for 1.1.0, and 2026-11-29/30 for 1.3.0; disposable GKE clusters). The controller's request timeout was
    set to the median POST latency, so roughly half the creates were cut:

    | oasgen-provider | Trials where a POST timed out | Re-sent | Runs for one CR |
    |---|---|---|---|
    | 0.74.0 | 4 | 3 | 2, 3, 2 |
    | 0.75.0 | 2 | 2 | 2, 2 (0.75.0's fix did not take effect, oasgen-provider#746) |
    | 0.76.0 | 1 | 0 | 1 |
    | 0.84.0 | 6 | 0 | 1, 1, 1, 1, 1, 1 |
    | 0.86.0 | 5 | 0 | 1, 1, 1, 1, 1 |
    | 0.87.0 | 4 | 0 | 1, 1, 1, 1 |
    | 0.90.0 | 4 | 0 | 1, 1, 1, 1 |
    | 0.91.1 | 8 | 0 | 1, 1, 1, 1, 1, 1, 1, 1 |
    | 0.96.0 | 7 | 0 | 1, 1, 1, 1, 1, 1, 1 |
    | 1.0.0 | 0 (of 8 trials) | n/a | 1, 1, 1, 1, 1, 1, 1, 1 |
    | 1.1.0 | 4 (of 8 trials) | 0 | 1, 1, 1, 1, 1, 1, 1, 1 |
    | 1.3.0 | 6 (of 8 trials) | 0 | 1, 1, 1, 1, 1, 1, 1, 1 |

    On 1.0.0 each of the 8 trials created exactly 1 run, but none of the 8 POSTs was actually cut by
    the shortened timeout, so this run adds no lost-response evidence beyond 0.96.0 (7 of 7 not
    re-sent) and 0.98.0 (2 of 2 not re-sent).

    On 1.1.0 (lr102, its own cluster after run 102), 4 of the 8 POSTs were cut and none was re-sent;
    every trial left exactly 1 run. The 3 CRs that stayed at
    `CreateOutcomeUnknown` were cleared by writing `status.id`.

    On 1.3.0, 6 of the 8 POSTs were cut and none was re-sent; every trial left exactly 1 run. The 6
    CRs at `CreateOutcomeUnknown` were each remedied by patching `status.id`.

    Controls: a trial at the default timeout, and every trial whose POST did not time out, left exactly
    one run. 0.73.0 has the same create path as 0.74.0 and was not measured separately.
  - **What happens instead from 0.76.0 (measured on 0.76.0, 0.84.0, 0.86.0, 0.87.0, 0.90.0, 0.91.1 and 0.96.0), for a kind with no `findby`:** the controller cannot check
    whether the create landed, so it stops and waits. The CR shows `Ready=False` with reason
    `CreateOutcomeUnknown`, carries only the `krateo.io/external-create-pending` annotation, and its
    `Synced` message says `cannot determine creation result … this kind declares no findby verb`. The
    object exists once in Azure DevOps. Exposed: the same 6 kinds as the race above, whose `get`
    reads `status.id` or `status.pushId`.
  - **Remedy, measured on 0.76.0 (1 CR), 0.84.0 (6 of 6), 0.86.0 (5 of 5), 0.87.0 (4 of 4), 0.90.0 (4 of 4), 0.91.1 (8 of 8) and 0.96.0 (7 of 7), each CR `Ready=True` about 3 minutes later with no new run:** find the object in Azure DevOps, write its id into the field the
    `get` reads, and wait one poll. For example:
    `kubectl patch runs.azuredevops.krateo.io <name> --subresource=status --type=merge -p '{"status":{"id":<id>}}'`.
    The patch must use `--subresource=status`; without it the API server accepts the patch and drops
    the status. On the measured CR, `Ready=True` followed about 3 minutes later with the same id. The
    controller added `external-create-succeeded` itself, and no new run was created. One CR on 0.76.0,
    six on 0.84.0, five on 0.86.0, four on 0.87.0, four on 0.90.0, eight on 0.91.1 and seven on 0.96.0; the vendor's run ids were checked each time.
  - **When the object exists, do not remove the `krateo.io/external-create-pending` annotation**,
    whatever the `Synced` message suggests. On 0.76.0, removing it alone made the controller create again in the same
    second, and the existing object was left untracked. This was measured by github-provider-kog on
    GitHub (krateo-blueprints/github-provider-kog#95), not on this chart.
  - **Skip 0.77.0.** On 0.77.0 only, a kind *with* a `findby` whose create did not land (its list
    matches nothing) reports `Creating` indefinitely, with nothing that points a person at it
    (oasgen-provider#758, reverted by #759 for 0.78.0). 15 of this chart's 25 kinds have a `findby`.
    On 0.76.0, which this release pins, that case reports `CreateOutcomeUnknown` instead. This was
    oasgen-provider's reading of its source; the state was later measured on 0.89.0, 0.90.0, 0.91.1 and 0.96.0, and
    it does not clear by itself (see [the known issue](#known-issue-a-create-interrupted-by-a-network-error-can-leave-a-cr-stuck)).
  - **Still on 0.73.0 to 0.75.0?** The duplicate shows as a CR carrying both
    `external-create-failed` and `external-create-succeeded`, with a Warning Event
    `CannotCreateExternalResource` whose message contains `making request:`. Remove the extra objects
    in Azure DevOps; the CR keeps tracking the one in its `status.id`. From 0.76.0 that annotation
    pair no longer appears, because a lost response is no longer recorded as a failed create.

Do not stop at **0.59.0**: there, an `rdc.env` change never reaches a running controller
(oasgen-provider#599, fixed in 0.60.0). Moving back to an earlier version was not tested; treat
each upgrade as forward only.

**Stale generated CRD (fixed in 0.63.1).** Up to 0.63.0, the provider can keep serving an
outdated generated CRD. This happens when a RestDefinition's OpenAPI document changes and the
provider first sees the change while that kind's controller Deployment is absent. The provider
recreates the Deployment and records the new document hash in `status`, but does not re-render the
CRD. The status then looks healthy, so only comparing the served CRD with the document reveals it.
Measured 2026-11-13 on a disposable GKE cluster, by deleting a kind's controller Deployment and
adding a property to its document within one provider poll:

- **0.62.0:** both test kinds kept their old CRD, and a third poll did not fix it. A kind edited
  with its Deployment present picked the property up.
- **Repair on 0.62.0:** with the controller Deployment Ready,
  `kubectl -n krateo-system patch restdefinition <name> --subresource=status --type=merge -p '{"status":{"oasHash":""}}'`
  re-rendered the CRD in 17 s. Run it only while the Deployment exists. According to
  oasgen-provider, patching while it is absent forms the stale state again; this chart has not
  tested that.
- **An upgrade to a new provider version clears it.** Every definition is re-rendered once (on by
  default since 0.53.0). The stale kind regenerated during the upgrade to 0.63.1 with no patch.
  This corrects the 0.3.0 release notes, which said an upgrade does not clear it, as upstream had
  first stated. A restart at the same version does not re-render.
- **0.63.1:** the same sequence left no stale CRD.

0.63.0 changes nothing about `not`. It moved the CRD generator to a version that could emit richer
`not` subschemas, but a `not` in an OpenAPI document never reaches the generator through a
RestDefinition (oasgen-provider#396), so no document is affected. This was measured by
github-provider-kog against the released binaries. An earlier version of this page said 0.63.0
"starts enforcing" such constraints; that repeated oasgen-provider's 0.63.0 release note, corrected
in oasgen-provider#639.

### Upgrading oasgen-provider from 0.56.0 to 0.57.0

CRDs chart first, then the provider. **Forward only:** a CR reconciled by 0.57.0 is not supported
by 0.56.0 again (oasgen-provider#544 changes how custom-resource paths are read, #545 removes the
per-resource Secret Role). Then continue to 0.76.0 as above.

## Migrating from the classic provider

Both use `azuredevops.krateo.io` and several of the same plural names, so they **cannot run side
by side**. The path, documented in full in Phase 5, is: orphan the classic CRs so nothing is
deleted in Azure DevOps, uninstall the classic provider and its CRDs, install this chart, then
re-apply equivalent CRs. On the first reconcile, `findby` adopts the existing resources.

## Migrating from the legacy KOG chart

That chart used group `azuredevops.ogen.krateo.io`, so it can coexist with this one. Move CRs
across, then uninstall it. If the cluster still runs an oasgen-provider older than 0.20.0, follow
oasgen-provider's `docs/migrating-from-pre-0.20.md` **before** anything else. Getting the
CRD-chart split in the wrong order deletes every RestDefinition and generated CR.
