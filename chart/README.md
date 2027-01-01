# azuredevops-provider-kog

Azure DevOps objects as Kubernetes resources: projects, Git repositories, pipelines, environments,
checks, feeds, groups, permissions and service connections, under `azuredevops.krateo.io`. The chart
holds only RestDefinitions and the trimmed OpenAPI documents they read.
[oasgen-provider](https://github.com/krateo-platformops/oasgen-provider) generates a CRD and runs one
controller per kind. Azure DevOps Services (the cloud service) only.

A second chart, `azuredevops-provider-kog-config`, tells those controllers which credential to use.

## Before you install

- Kubernetes 1.36 or later.
- One installation per kind and cluster: a second one that shares a kind is refused. The check reads CustomResourceDefinitions
  and RestDefinitions; without that right, set `checkExistingInstallation: false`.
- On chart 0.33.1 and older, do not create a second copy with the same kinds: oasgen-provider refuses it, and its
  RestDefinitions then stay in deletion
  ([known issue](https://github.com/krateo-blueprints/azuredevops-provider-kog/blob/main/docs/usage.md#one-installation-per-kind-and-cluster)).
- `oasgen-provider-crds`, then `oasgen-provider`, both 1.21.0 or later
  ([commands](https://github.com/krateo-blueprints/azuredevops-provider-kog/blob/main/examples/dev-cluster/README.md)).
- Not the classic `azuredevops-provider` on the same cluster: it uses the same API group
  ([migration](https://github.com/krateo-blueprints/azuredevops-provider-kog/blob/main/docs/usage.md#migrating-from-the-classic-provider)).
- A Secret with an Azure DevOps personal access token (PAT), in the namespace you install into
  (`krateo-system` below). Name `azuredevops-pat`, keys `username` (any non-empty value) and `token`:

```sh
kubectl -n krateo-system create secret generic azuredevops-pat \
  --from-literal=username=kog --from-literal=token="$AZURE_DEVOPS_PAT"
```

Or a Microsoft Entra access token instead of a PAT, from 0.37.0:
[signing in without a PAT](https://github.com/krateo-blueprints/azuredevops-provider-kog/blob/main/docs/usage.md#signing-in-without-a-pat).

## Install

This chart first, the config chart second. Use one of the two ways.

`rds` lists this chart's RestDefinitions, those of its `resourceGroup`, and not other providers' in the
namespace. Define it in your shell; the steps below use it.

```sh
VERSION=0.39.1
rds() {
  kubectl get restdefinitions.ogen.krateo.io -n krateo-system \
    -o jsonpath='{range .items[?(@.spec.resourceGroup=="azuredevops.krateo.io")]}restdefinitions.ogen.krateo.io/{.metadata.name}{"\n"}{end}'
}
```

If you changed `resourceGroup`, put your value in `rds` and wherever this page says `azuredevops.krateo.io`.

### Keep the name short

A RestDefinition whose name is longer than 52 characters never becomes Ready on these oasgen-provider versions:

- 1.22.0 to 1.24.0;
- 1.24.1, which you must not install: its charts run 1.25.0's images;
- 1.25.0.

It stays `Ready=False`, with a message that says `must be no more than 63 bytes` (measured with 1.24.0 and 1.25.0, and
with 1.22.0 on test definitions; 1.23.0 has the same code). oasgen-provider 1.24.2 repairs it
([release notes](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.24.2)); measured with this chart,
see the table. 1.26.0 and later have the repair too, so 1.26.2, which this chart version pins, is fine
([release notes](https://github.com/krateo-platformops/oasgen-provider/releases/tag/1.26.0)). The floor of this chart
stays 1.21.0, so keep the name short unless you know the cluster runs 1.24.2, or 1.26.0 or later.

This chart names each RestDefinition `<release name>-<kind in lower case>`, and the longest kind names take 32
characters with the hyphen. So, with all 25 kinds, on the versions listed above:

- With helm, the release name can have at most **20** characters. `ado`, used below, is within it.
  `azuredevops-provider-kog` is not: the RestDefinitions of `ServiceEndpointServicePrincipal` and
  `ServiceEndpointUsernamePassword` get names that are too long.
- Through Krateo, the name of the provider composition can have at most **11** characters: the release name is that
  name, a hyphen and 8 more characters.

Measured with all 25 kinds, one install each (`-`: not measured):

| Installed with | Name | Chart 0.35.0 on 1.24.0 | Chart 0.36.0 on 1.24.2 |
|---|---|---|---|
| helm | 20 characters | 25 of 25 | - |
| helm | 21 characters | 23 of 25 | - |
| helm | `azuredevops-provider-kog` (24) | 23 of 25 | 25 of 25 |
| helm | 30 characters ([gives 62](#a-name-of-exactly-62-characters)) | - | 23 of 25 |
| Krateo | `ado` | 25 of 25 | 25 of 25 |
| Krateo | 11 characters | 25 of 25 | - |
| Krateo | 12 characters | 23 of 25 | - |
| Krateo | `azuredevops-provider-kog` (24) | 17 of 25 | 25 of 25 |

A kind that is not Ready after a new install has no controller, so nothing handles its resources.

#### A name of exactly 62 characters

A RestDefinition whose name is exactly 62 characters does not deploy on any oasgen-provider from 1.18.0 on, 1.26.2
included (measured on 1.18.0, 1.22.0, 1.24.0, 1.24.2, 1.26.1 and 1.26.2;
[oasgen-provider#1431](https://github.com/krateo-platformops/oasgen-provider/issues/1431)). With all 25 kinds, do
not use:

- with helm, a release name of 30, 35, 38, 40, 41, 43, 46, 47, 48, 49, 50, 52 or 53 characters;
- through Krateo, a composition name of 21, 26, 29, 31, 32, 34, 37, 38, 39, 40, 41, 43 or 44 characters.

`azuredevops-provider-kog` (24 characters) is none of these, with helm or through Krateo.

Choose the name before the first install. Do not rename an existing installation: a new release name means new
RestDefinitions, which the chart refuses while the old ones exist. Upgrade with the name it was installed with
(`helm list -n krateo-system` shows it).

### With helm

```sh
helm install ado oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog \
  --version "$VERSION" --namespace krateo-system
rds | wc -l
```

That must print 25, or the number of names in `kinds`. If it prints less, run it again: the wait below
would only cover what exists. Then:

```sh
kubectl wait -n krateo-system --for=condition=Ready $(rds) --timeout=10m
```

Then the config chart:

```sh
helm install ado-config oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog-config \
  --version "$VERSION" --namespace krateo-system
```

### Through Krateo

Needs [core-provider](https://github.com/krateo-platformops/core-provider). Register both charts:

```sh
kubectl apply -f - <<YAML
apiVersion: core.krateo.io/v1alpha1
kind: CompositionDefinition
metadata: {name: azuredevops-provider-kog, namespace: krateo-system}
spec:
  chart:
    url: oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog
    version: "$VERSION"
---
apiVersion: core.krateo.io/v1alpha1
kind: CompositionDefinition
metadata: {name: azuredevops-provider-kog-config, namespace: krateo-system}
spec:
  chart:
    url: oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog-config
    version: "$VERSION"
YAML
kubectl wait compositiondefinitions azuredevops-provider-kog azuredevops-provider-kog-config \
  -n krateo-system --for=condition=Ready --timeout=10m
```

Then create the provider composition. The chart values go under `spec`:

```sh
kubectl apply -f - <<YAML
apiVersion: composition.krateo.io/v$(echo "$VERSION" | tr . -)
kind: AzuredevopsProviderKog
metadata: {name: ado, namespace: krateo-system}
spec: {}
YAML
```

Wait for its RestDefinitions:

```sh
rds | wc -l
```

That must print 25, or the number of names in `kinds`. If it prints less, run it again: the wait below
would only cover what exists. Then:

```sh
kubectl wait -n krateo-system --for=condition=Ready $(rds) --timeout=10m
```

Then create the second composition:

```sh
kubectl apply -f - <<YAML
apiVersion: composition.krateo.io/v$(echo "$VERSION" | tr . -)
kind: AzuredevopsProviderKogConfig
metadata: {name: ado-config, namespace: krateo-system}
spec: {}
YAML
```

The config composition stays `Ready=Unknown` with reason `ZeroEvidence` (and `Synced=True`): its objects are
Configurations, which have no status for Krateo to judge, so this is its healthy state.

## Values

| Value | Default | Effect |
|---|---|---|
| `resourceGroup` | `azuredevops.krateo.io` | API group of every generated CRD. Do not change it on an installed release. |
| `kinds` | `[]` (all 25) | Kinds to render, by name. Each one costs a controller pod. Delete a kind's resources before removing it. |
| `checkExistingInstallation` | `true` | Refuse a kind another installation owns. `false` if you may not read CRDs or RestDefinitions. |

Kind names: `CheckApproval`, `CheckExclusiveLock`, `CheckRequiredTemplate`, `CheckTask`, `Environment`,
`Feed`, `FeedPermission`, `GitPush`, `GitRepository`, `Group`, `GroupMembership`, `Pipeline`,
`PipelinePermission`, `PolicyBuildValidation`, `PolicyRequiredReviewers`, `PolicyStatus`, `PullRequest`,
`Queue`, `RepositoryPermission`, `Run`, `ServiceEndpointGitHubToken`, `ServiceEndpointServicePrincipal`,
`ServiceEndpointToken`, `ServiceEndpointUsernamePassword`, `TeamProject`.

`global` is added by Krateo. Do not set it.

## Try it

An empty environment in a project you already have. Replace the two placeholders, and use a name that
does not exist yet: a resource that names an existing environment adopts it, and deleting the resource
then deletes that environment.

```sh
kubectl apply -f - <<'YAML'
apiVersion: azuredevops.krateo.io/v7-1
kind: Environment
metadata: {name: kog-try, namespace: krateo-system}
spec:
  configurationRef: {name: azuredevops, namespace: krateo-system}
  organization: <organization>
  project: <project>
  name: kog-try
YAML
kubectl wait environments.azuredevops.krateo.io/kog-try -n krateo-system --for=condition=Ready --timeout=5m
kubectl delete environments.azuredevops.krateo.io/kog-try -n krateo-system
```

More: [examples](https://github.com/krateo-blueprints/azuredevops-provider-kog/blob/main/docs/examples.md),
[API](https://github.com/krateo-blueprints/azuredevops-provider-kog/blob/main/docs/api.md).

## Deleting a resource does not always delete the Azure DevOps object

- `GitPush`, `Run` and `PipelinePermission` have no delete: deleting the resource only releases it.
- A resource whose create never got as far as recording an id is released, and the object may stay
  ([which kinds, and how to clean up](https://github.com/krateo-blueprints/azuredevops-provider-kog/blob/main/docs/usage.md#kinds-that-can-leave-an-object-behind-in-azure-devops)).
- `GitRepository`, `TeamProject` and `Feed` go to a recycle bin. A deleted feed keeps its name reserved.
- Delete environment checks before their `Environment`, or they get stuck
  ([why, and the fix](https://github.com/krateo-blueprints/azuredevops-provider-kog/blob/main/docs/usage.md#known-issue-deleting-an-environment-before-its-checks-leaves-the-check-resources-stuck-measured)).

## Remove

In this order. Do not remove this chart while resources of its kinds exist: Kubernetes keeps their
RestDefinitions in `Terminating`, and the OpenAPI documents the controllers read are already gone.

1. Delete your resources and wait until none are left (checks before environments). This must print nothing:

   ```sh
   kubectl get "$(kubectl api-resources --api-group=azuredevops.krateo.io -o name \
     | grep -v configurations | paste -sd, -)" -A
   ```

   Then save the names of the RestDefinitions. You need them to remove their
   [key Secrets](#what-stays-after-removal) afterwards:

   ```sh
   rds | sed 's|.*/||' > azuredevops-restdefinitions.txt
   ```

2. Remove the config chart, then this chart.

   - helm, with the release names you installed with (`helm list -n krateo-system` shows them):

     ```sh
     helm uninstall ado-config -n krateo-system
     helm uninstall ado -n krateo-system
     ```

   - Krateo:

     ```sh
     kubectl delete azuredevopsproviderkogconfigs.composition.krateo.io ado-config -n krateo-system
     kubectl delete compositiondefinition azuredevops-provider-kog-config -n krateo-system
     kubectl delete azuredevopsproviderkogs.composition.krateo.io ado -n krateo-system
     ```

     Run `rds` until it prints nothing, then:

     ```sh
     kubectl delete compositiondefinition azuredevops-provider-kog -n krateo-system
     ```

3. `rds` must print nothing, with helm too. Delete the Secret if nothing else uses it. Keep `oasgen-provider` until then.

If you removed this chart while a resource still existed, that resource stays in deletion, and its `Ready`
message names what its controller misses. Do not remove the finalizer: the Azure DevOps object would stay.
Give back what is missing, with the same chart version:

- the Secret (under [Before you install](#before-you-install)) and the config chart (under [Install](#install);
  through Krateo, only its `CompositionDefinition` and composition);
- for `configmaps "<name>" not found`, that one ConfigMap. `<name>` is `<release>-<kind in lower case>`:

  ```sh
  helm template <release> oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog --version "$VERSION" \
    --namespace krateo-system --show-only templates/configmap-<kind>.yaml | kubectl apply -f -
  ```

Do not create the provider composition again for this: it gets a new release name and cannot take over the
kind. The controller deletes the Azure DevOps object at its next retry. Then remove the config chart, the
ConfigMap and the Secret again.

## What stays after removal

Removed: the RestDefinitions, the CRDs of the 25 kinds, their controllers, and the controllers'
ServiceAccounts, roles, bindings and ConfigMaps.

Kept:

- The `<Kind>Configuration` CRDs, one per kind, and any Configuration object you made yourself. While those CRDs
  exist, Kubernetes also lists their API version as the `APIService` `v1alpha1.azuredevops.krateo.io`.
- The `MutatingAdmissionPolicy` and `MutatingAdmissionPolicyBinding`
  `krateo-oas-version-azuredevops-krateo-io`.
- The controllers' Leases in the namespace, and Kubernetes events.
- One Secret per kind, `<release>-<kind in lower case>-controller-digest-key` (oasgen-provider 1.22.0 or later). It
  holds a random key that the controller uses to notice a changed Secret value. It is not a credential, and it is safe to
  delete once the RestDefinition and all resources of its kind are gone.
- Your PAT or token Secret.
- Everything in Azure DevOps that you did not delete through a resource.

To remove the first two, when nothing else uses the `azuredevops.krateo.io` group:

```sh
kubectl get crd -o name | grep 'configurations\.azuredevops\.krateo\.io$' | xargs kubectl delete
kubectl delete mutatingadmissionpolicybinding,mutatingadmissionpolicy krateo-oas-version-azuredevops-krateo-io
```

To remove this installation's key Secrets, use the list saved in step 1 of [Remove](#remove). A name whose
RestDefinition still exists is skipped, so another installation keeps its keys. Do not delete every
`*-controller-digest-key` Secret: other providers use the same ending.

```sh
now=$(rds) && for rd in $(cat azuredevops-restdefinitions.txt); do
  echo "$now" | grep -q "/$rd\$" ||
    kubectl delete secret "$rd-controller-digest-key" -n krateo-system --ignore-not-found
done
```

Without the list, delete them one by one, by the names above.
