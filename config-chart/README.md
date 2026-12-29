# azuredevops-provider-kog-config

One `<Kind>Configuration` per kind for
[azuredevops-provider-kog](https://github.com/krateo-blueprints/azuredevops-provider-kog), all with the
same name and all reading one Secret that holds an Azure DevOps personal access token (PAT), with the
right `api-version` for each call. The chart holds no credential.

## Before you install

- `oasgen-provider-crds` and `oasgen-provider` 1.21.0 or later.
- `azuredevops-provider-kog` of the same version, installed first, with its RestDefinitions `Ready`.
  Without it this chart fails: its kinds are not served yet.
- A Secret in the namespace you install into (`krateo-system` below). Name `azuredevops-pat`, keys
  `username` (any non-empty value) and `token`:

```sh
kubectl -n krateo-system create secret generic azuredevops-pat \
  --from-literal=username=kog --from-literal=token="$AZURE_DEVOPS_PAT"
```

## Install

With helm, after the provider chart:

```sh
VERSION=0.36.1
helm install ado-config oci://ghcr.io/krateo-blueprints/charts/azuredevops-provider-kog-config \
  --version "$VERSION" --namespace krateo-system
```

Through Krateo: a `CompositionDefinition` for this chart, then an `AzuredevopsProviderKogConfig`
composition whose `apiVersion` is `composition.krateo.io/v` followed by the chart version with `-` for `.`. The full steps for both charts, in order,
are in the
[provider chart's README](https://github.com/krateo-blueprints/azuredevops-provider-kog/blob/main/chart/README.md#install).

The config composition stays `Ready=Unknown` with reason `ZeroEvidence` (and `Synced=True`): its objects are
Configurations, which have no status for Krateo to judge, so this is its healthy state.

## Values

| Value | Default | Effect |
|---|---|---|
| `resourceGroup` | `azuredevops.krateo.io` | Must match the provider chart. |
| `configurationName` | `azuredevops` | The name your resources put in `spec.configurationRef.name`. |
| `secretName` | `azuredevops-pat` | The Secret, in the release namespace. |
| `usernameKey` | `username` | Key of the Secret holding the username. |
| `tokenKey` | `token` | Key of the Secret holding the PAT. |
| `kinds` | `[]` (all) | Kinds to configure. Must not name a kind the provider chart does not render. |

Names are lower-case letters, digits, `-` and `.`; Secret keys are letters, digits, `-`, `_` and `.`. Anything else is refused.

`global` is added by Krateo. Do not set it.

## Try it

Create the
[example environment](https://github.com/krateo-blueprints/azuredevops-provider-kog/blob/main/chart/README.md#try-it)
with `configurationRef: {name: azuredevops, namespace: krateo-system}`.

## Remove

Remove this chart **after** your Azure DevOps resources are gone and **before** the provider chart.
A resource deleted without its Configuration cannot reach Azure DevOps.

- helm: `helm uninstall ado-config -n krateo-system` (use the release name you installed with; `helm list -n krateo-system`
  shows it)
- Krateo, with the names used in the provider chart's README:

  ```sh
  kubectl delete azuredevopsproviderkogconfigs.composition.krateo.io ado-config -n krateo-system
  kubectl delete compositiondefinition azuredevops-provider-kog-config -n krateo-system
  ```

## What stays after removal

The Configuration objects this chart made are removed. Your PAT Secret stays, and so does everything in
Azure DevOps. The CRDs belong to the provider chart; see
[what it keeps](https://github.com/krateo-blueprints/azuredevops-provider-kog/blob/main/chart/README.md#what-stays-after-removal).
