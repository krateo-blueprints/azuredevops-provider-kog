#!/usr/bin/env bash
# Tests the one-installation check (chart/templates/once.yaml) without a cluster: the kind table against the rd-*
# templates, and the decision on fake objects, each branch with a mutated copy that must turn a case red.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

table="$(sed -n '/define "azuredevops-provider-kog.plurals"/,/{{- end -}}/p' "$root/chart/templates/_helpers.tpl" |
  grep -E '^[A-Za-z]+: [a-z]+$' | cut -d: -f1 | sort)"
rds="$(sed -n 's/^    kind: \([A-Za-z]*\)$/\1/p' "$root"/chart/templates/rd-*.yaml | sort)"
[ "$table" = "$rds" ] || { echo "::error::the kind table differs from the rd-* templates"; diff <(echo "$table") <(echo "$rds"); exit 1; }
[ "$(echo "$table" | wc -l | tr -d ' ')" = 25 ] || { echo "::error::expected 25 kinds"; exit 1; }
echo "ok: the kind table lists the 25 kinds of the rd-* templates"

cp -R "$root/chart" "$tmp/chart"
cat > "$tmp/chart/templates/zz-test.yaml" <<'EOF'
{{- if .Values.test }}
{{- $owners := include "azuredevops-provider-kog.foreignOwners" (dict "root" . "crds" (.Values.test.crds | default dict)) }}
{{- $refused := "" }}
{{- if $owners }}
{{- $refused = include "azuredevops-provider-kog.ownerExists" (dict "owners" $owners "restDefinitions" (.Values.test.rds | default list)) }}
{{- end }}
apiVersion: v1
kind: ConfigMap
metadata:
  name: verdict
data:
  verdict: {{ ternary "refused" "allowed" (eq $refused "true") }}
{{- end }}
EOF
# The schema is closed; the copy used here does not need it.
rm "$tmp/chart/values.schema.json"
sed "s/CHART_VERSION/0.0.0-ci/g" "$root/chart/Chart.yaml" > "$tmp/chart/Chart.yaml"

crd() { printf '"%s":{"metadata":{"annotations":{"krateo.io/owned-by-restdefinition":"%s"}}}' "$1" "$2"; }
rd() { printf '{"metadata":{"namespace":"%s","name":"%s"}}' "${1%/*}" "${1#*/}"; }
repo=gitrepositories.azuredevops.krateo.io

# name | wanted | kinds (JSON) | resourceGroup | crds | rds
cases=(
  "owner is ours|allowed|[]|azuredevops.krateo.io|{$(crd $repo ns/me-gitrepository)}|[$(rd ns/me-gitrepository)]"
  "foreign owner, still there|refused|[]|azuredevops.krateo.io|{$(crd $repo other/a-gitrepository)}|[$(rd other/a-gitrepository)]"
  "same release name, other namespace|refused|[]|azuredevops.krateo.io|{$(crd $repo other/me-gitrepository)}|[$(rd other/me-gitrepository)]"
  "foreign owner, gone|allowed|[]|azuredevops.krateo.io|{$(crd $repo other/a-gitrepository)}|[$(rd other/b-gitrepository)]"
  "no annotation|allowed|[]|azuredevops.krateo.io|{\"$repo\":{\"metadata\":{\"name\":\"$repo\"}}}|[$(rd other/a-gitrepository)]"
  "no CRD|allowed|[]|azuredevops.krateo.io|{}|[$(rd other/a-gitrepository)]"
  "disjoint kinds|allowed|[\"Feed\"]|azuredevops.krateo.io|{$(crd $repo other/a-gitrepository)}|[$(rd other/a-gitrepository)]"
  "shared kind|refused|[\"Feed\",\"GitRepository\"]|azuredevops.krateo.io|{$(crd $repo other/a-gitrepository)}|[$(rd other/a-gitrepository)]"
  "other resourceGroup|allowed|[]|other.example.org|{$(crd $repo other/a-gitrepository)}|[$(rd other/a-gitrepository)]"
)

run() { # prints the failed cases, one per line
  local c name want kinds group crds rds got
  for c in "${cases[@]}"; do
    IFS='|' read -r name want kinds group crds rds <<<"$c"
    printf '{"kinds":%s,"resourceGroup":"%s","test":{"crds":%s,"rds":%s}}' "$kinds" "$group" "$crds" "$rds" > "$tmp/values.json"
    got="$(helm template me "$tmp/chart" -n ns -f "$tmp/values.json" --show-only templates/zz-test.yaml |
      sed -n 's/^  verdict: //p')"
    [ "$got" = "$want" ] || echo "$name: wanted $want, got ${got:-nothing}"
  done
}

failed="$(run)"
[ -z "$failed" ] || { echo "::error::$failed"; exit 1; }
echo "ok: ${#cases[@]} cases"

helpers="$tmp/chart/templates/_helpers.tpl"
cp "$helpers" "$tmp/helpers.orig"
control() { # <branch> <sed expression>: the mutation must change the file and turn at least one case red
  sed "$2" "$tmp/helpers.orig" > "$helpers"
  if cmp -s "$helpers" "$tmp/helpers.orig"; then echo "::error::control '$1' changed nothing"; exit 1; fi
  local red
  red="$(run)"
  [ -n "$red" ] || { echo "::error::control '$1' left every case green"; exit 1; }
  echo "ok: control '$1' is red: $(echo "$red" | cut -d: -f1 | paste -sd, -)"
}
control "own owner not excluded" 's/if and $owner (ne $owner $me)/if $owner/'
control "no annotation read as an owner" 's|restdefinition" "" $crd|restdefinition" "other/a-gitrepository" $crd|'
control "gone owner counted" 's/{{- \$exists -}}$/true/'
control "live owner ignored" 's/{{- \$exists = "true" -}}//'
control "kinds ignored" 's/if include "azuredevops-provider-kog.kindEnabled" (list $root $kind)/if true/'
control "resourceGroup ignored" 's/$plural $root.Values.resourceGroup/$plural "azuredevops.krateo.io"/'
