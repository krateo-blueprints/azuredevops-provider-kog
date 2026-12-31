#!/usr/bin/env bash
# Text fields are checked and quoted, in both charts and without a cluster: every text value is written quoted, and
# values.schema.json accepts a valid name and refuses an invalid one. Each check has a control that must turn it red.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "::error::$*"; exit 1; }
KUBE=(--kube-version 1.36.0)

for c in chart config-chart; do
  cp -R "$root/$c" "$tmp/$c"
  sed "s/CHART_VERSION/0.0.0-ci/g" "$root/$c/Chart.yaml" > "$tmp/$c/Chart.yaml"
done

# 1. Every line that writes a value into a manifest quotes it (control lines such as `if` and `range` write nothing).
unquoted() { grep -rnE '\{\{-? *(printf [^}]*)?\$?\.Values\.' "$1" --include='*.yaml' | grep -vE '\| *quote *-?\}\}'; }
for c in chart config-chart; do
  if unquoted "$tmp/$c/templates"; then fail "$c writes a value without quote"; fi
  cp -R "$tmp/$c/templates" "$tmp/control-$c"
  echo 'name: {{ .Values.resourceGroup }}' > "$tmp/control-$c/zz.yaml"
  unquoted "$tmp/control-$c" > /dev/null || fail "control: an unquoted value in $c was not found"
done
echo "ok: every value is written quoted"

# 2. The schema: chart | field | valid | invalid
render() { helm template x "$tmp/$1" -n ns "${KUBE[@]}" --set-string "$2=$3" 2>&1; }
while IFS='|' read -r c field valid invalid; do
  out="$(render "$c" "$field" "$valid")" || { echo "$out" | tail -5; fail "$c refuses $field=$valid"; }
  # The value arrives as text, also when it looks like a number.
  grep -qF "\"$valid" <<<"$out" || fail "$c: $field=$valid is not in the output as text"
  if out="$(render "$c" "$field" "$invalid")"; then fail "$c accepts $field=$invalid"; fi
  grep -q "$field" <<<"$out" || { echo "$out" | tail -5; fail "$c refused $field=$invalid for another reason"; }
  echo "ok: $c $field"
done <<'CASES'
chart|resourceGroup|other.example.org|not a name
config-chart|resourceGroup|other.example.org|not a name
config-chart|configurationName|123|Not_A_Name
config-chart|secretName|123|Not_A_Name
config-chart|usernameKey|123|not a key
config-chart|tokenKey|123|not a key
CASES

# With `bearer` the Secret reference is written as text too.
out="$(helm template x "$tmp/config-chart" -n ns "${KUBE[@]}" --set-string authentication=bearer,secretName=123,tokenKey=456)"
for want in 'name: "123"' 'key: "456"'; do
  grep -qF "$want" <<<"$out" || fail "config-chart: authentication=bearer does not write $want"
done
echo "ok: config-chart authentication=bearer"

# Control: without the schema the same invalid value is accepted, so it is the schema that refuses.
rm "$tmp/config-chart/values.schema.json"
render config-chart tokenKey "not a key" > /dev/null || fail "control: refused without the schema"
echo "ok: control, only the schema refuses"
