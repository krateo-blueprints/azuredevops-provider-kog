#!/usr/bin/env bash
# The config chart's `authentication` value, without a cluster: each value writes exactly its own sign-in method in every
# object, the schema refuses any other value, and the default output is the previous release's. Each check has a control
# that must turn it red. hack/render-check.py validates the same renders against the generated CRDs.
# Needs the git tag of BASELINE.
set -euo pipefail
# The last release before `authentication` existed. A later intended change of the default output fails here:
# move BASELINE to the release that carries it, in the pull request after that release, or drop check 3.
BASELINE=0.36.1
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "::error::$*"; exit 1; }

stamp() { sed 's/CHART_VERSION/0.0.0-ci/g' "$1/Chart.yaml" > "$1/Chart.tmp" && mv "$1/Chart.tmp" "$1/Chart.yaml"; }
mkdir "$tmp/new" "$tmp/old"
cp -R "$root/config-chart" "$tmp/new/"
git -C "$root" archive "$BASELINE" config-chart | tar -x -C "$tmp/old"
stamp "$tmp/new/config-chart"
stamp "$tmp/old/config-chart"
render() { local c="$1"; shift; helm template cfg "$tmp/$c/config-chart" -n krateo-system --kube-version 1.36.0 "$@"; }

# 1. Every object declares the wanted method and no other. A method is a key at 4 spaces directly under `authentication:`.
kinds="$(render old | grep -c '^kind: ')"
[ "$kinds" -gt 0 ] || fail "the $BASELINE config chart renders nothing"
methods() { awk '/^  [^ ]/ {a = ($0 == "  authentication:")} a && /^    [^ ]/ {print $1}' | sort | uniq -c | awk '{print $2 $1}' | xargs; }
only() { [ "$(methods < "$2")" = "$1:$kinds" ]; }
for m in basic bearer; do
  render new --set "authentication=$m" > "$tmp/$m.yaml"
  only "$m" "$tmp/$m.yaml" || fail "authentication=$m gives: $(methods < "$tmp/$m.yaml"), expected $m in $kinds objects"
done
if grep -qE 'usernameRef|passwordRef' "$tmp/bearer.yaml"; then fail "authentication=bearer still names the PAT fields"; fi
awk '{print} /^    bearer:$/ {print "    basic: {}"}' "$tmp/bearer.yaml" > "$tmp/both.yaml"
if only bearer "$tmp/both.yaml"; then fail "control: two methods in one object were accepted"; fi
if only bearer "$tmp/basic.yaml"; then fail "control: the wrong method was accepted"; fi
echo "ok: exactly one method in each of $kinds objects, basic and bearer"

# 2. The schema refuses any other value, and only the schema does.
if out="$(render new --set authentication=digest 2>&1)"; then fail "authentication=digest was accepted"; fi
grep -q authentication <<<"$out" || { echo "$out" | tail -5; fail "authentication=digest was refused for another reason"; }
cp -R "$tmp/new" "$tmp/noschema"
rm "$tmp/noschema/config-chart/values.schema.json"
render noschema --set authentication=digest > /dev/null || fail "control: refused without the schema"
echo "ok: an unknown value is refused, by the schema"

# 3. The default output is the previous release's; also when the value is missing, as after
# `helm upgrade --reuse-values` from a version that did not have it.
render old > "$tmp/old.yaml"
render new > "$tmp/default.yaml"
diff "$tmp/old.yaml" "$tmp/default.yaml" || fail "the default output differs from $BASELINE"
render new --set authentication=null > "$tmp/missing.yaml"
diff "$tmp/old.yaml" "$tmp/missing.yaml" || fail "the output without the value differs from $BASELINE"
if diff "$tmp/old.yaml" "$tmp/bearer.yaml" > /dev/null; then fail "control: bearer is the same as $BASELINE"; fi
echo "ok: the default output is the same as $BASELINE"
