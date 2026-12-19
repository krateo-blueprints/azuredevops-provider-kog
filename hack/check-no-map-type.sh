#!/usr/bin/env bash
# Fails when any OpenAPI document under the assets directory declares x-kubernetes-map-type.
# Usage: hack/check-no-map-type.sh [assets-dir] [templates-dir]   (defaults: chart/assets chart/templates)
set -euo pipefail
assets=${1:-chart/assets}
templates=${2:-chart/templates}

# Not vacuous: the number of documents must equal the number of RestDefinition templates, both computed.
docs=$(find "$assets" -maxdepth 1 -type f -name '*.yaml' 2>/dev/null | wc -l | tr -d ' ')
rds=$(find "$templates" -maxdepth 1 -type f -name 'rd-*.yaml' 2>/dev/null | wc -l | tr -d ' ')
if [ "$docs" -lt 1 ] || [ "$docs" -ne "$rds" ]; then
  echo "::error::expected one OpenAPI document per RestDefinition template: $docs document(s) in $assets, $rds rd-*.yaml in $templates (at least 1 required); a wrong path would otherwise pass this check vacuously"
  exit 1
fi

hits=$(grep -rl 'x-kubernetes-map-type' "$assets" || true)
if [ -n "$hits" ]; then
  echo "::error::x-kubernetes-map-type found in: $hits"
  echo "oasgen-provider >= 1.17.0 carries this extension into the generated CRD and treats the unnamed remote keys of an atomic map as drift."
  echo "Review whether Azure DevOps writes keys the custom resource does not name before declaring it, then update this check deliberately."
  exit 1
fi
echo "ok: $docs OpenAPI documents, none declares x-kubernetes-map-type"
