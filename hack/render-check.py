#!/usr/bin/env python3
"""Render every RestDefinition through oasgen-provider's own generator and check the result.

oasgen-render ships in the oasgen-provider image (/bin/oasgen-render) and runs the controller's
generation code without a cluster. Feeding it the chart's RestDefinitions and their OAS documents
gives the exact CRDs a cluster would get, so this check fails a PR on:

  1. any generation ERROR (severity "error": the controller would apply nothing);
  2. a query parameter of any verb surfacing as a spec field. oasgen merges the parameters of
     EVERY verb into the spec (oasgen-provider#498). excludedSpecFields can be edited since
     oasgen-provider 0.72.0 (#666), but fixing a missed exclusion later is a CRD change on every
     live cluster, so it must hold before release. A query parameter bound by a verb's
     fieldMapping (inQuery) is not a spec field and is allowed;
  3. the kinds enum in values.schema.json disagreeing with the kinds the templates guard.

Warnings are printed, not fatal: a few are known false positives (e.g. identifiers reached via
allOf, oasgen-provider#483).

Deliberate exceptions to (2) live in hack/render-check-allow.yaml, each with a stated reason.

  4. the config chart's objects failing the generated Configuration CRD schemas (missing or extra
     verbs, wrong auth shape), not declaring exactly the one sign-in method they were rendered for, or
     the config chart missing a kind. Checked per `authentication` value, each with controls that
     must be refused.

Usage: hack/render-check.py <rendered-chart.yaml> <chart-dir> <render-url> [<method>=<rendered-config-chart.yaml>...]
  rendered-chart.yaml   `helm template` output of the chart (with CHART_VERSION substituted)
  render-url            e.g. http://localhost:8081/render
  method                the config chart's `authentication` value the file was rendered with
"""
import copy, json, os, re, sys, urllib.request

import yaml


def validate(obj, schema, where, errs):
    """Structural-schema check: types, required fields, and no unknown fields (the API server
    prunes or rejects those), for the subset Configuration CRDs use."""
    t = schema.get("type")
    if t == "object" or "properties" in schema:
        if not isinstance(obj, dict):
            errs.append(f"{where}: expected object"); return
        props = schema.get("properties", {})
        for r in schema.get("required", []):
            if r not in obj:
                errs.append(f"{where}.{r}: required")
        if not schema.get("x-kubernetes-preserve-unknown-fields") and "additionalProperties" not in schema:
            for k in obj:
                if k not in props:
                    errs.append(f"{where}.{k}: unknown field (the generated CRD does not declare it)")
        for k, v in obj.items():
            if k in props:
                validate(v, props[k], f"{where}.{k}", errs)
    elif t == "string" and not isinstance(obj, str):
        errs.append(f"{where}: expected string, got {type(obj).__name__}")


def check_config(objs, ccrds, method):
    """The config chart's objects, rendered with authentication=<method>, against the Configuration CRDs."""
    errs, seen = [], set()
    for obj in objs:
        k = obj["kind"]
        seen.add(k)
        crd = ccrds.get(k)
        if not crd:
            errs.append(f"{k} is rendered, but no RestDefinition generates it"); continue
        spec_schema = crd["spec"]["versions"][0]["schema"]["openAPIV3Schema"]["properties"]["spec"]
        validate(obj.get("spec", {}), spec_schema, f"{k}.spec", errs)
        # rest-dynamic-controller takes one of the declared methods in no fixed order, so there must be one only.
        methods = sorted(obj.get("spec", {}).get("authentication") or {})
        if methods != [method]:
            errs.append(f"{k}.spec.authentication: declares {methods}, expected exactly ['{method}']")
        # The CRD does not mark the per-verb blocks required, but a verb without its block
        # sends no api-version and Azure DevOps rejects the call: every declared verb is needed.
        q_schema = spec_schema.get("properties", {}).get("configuration", {}).get("properties", {}).get("query", {})
        q_obj = obj.get("spec", {}).get("configuration", {}).get("query", {})
        for verb in q_schema.get("properties", {}):
            if verb not in q_obj:
                errs.append(f"{k}.spec.configuration.query.{verb}: missing (the {verb} verb would send no api-version)")
    for k in sorted(set(ccrds) - seen):
        errs.append(f"{k} is not rendered")
    return errs


def check_config_controls(objs, ccrds, method):
    """Each planted fault must be refused, with the expected words, or the check itself is broken."""
    def planted(change):
        o, c = copy.deepcopy(objs), copy.deepcopy(ccrds)
        change(o[0]["spec"]["authentication"], c[o[0]["kind"]]["spec"]["versions"][0]["schema"]
               ["openAPIV3Schema"]["properties"]["spec"]["properties"]["authentication"]["properties"])
        return check_config(o, c, method)

    def drop_key(auth, _):
        next(iter(auth[method].values())).pop("key")

    controls = {
        "a second method": (lambda auth, _: auth.update({"other": {}}), "expected exactly"),
        "no method": (lambda auth, _: auth.clear(), "expected exactly"),
        "a Secret reference without its key": (drop_key, ".key: required"),
        "a CRD without the method": (lambda _, props: props.pop(method), "unknown field"),
    }
    failures = []
    for name, (change, words) in controls.items():
        if any(words in e for e in planted(change)):
            print(f"ok: control, authentication={method}: {name} is refused")
        else:
            failures.append(f"control, authentication={method}: {name} was not refused")
    return failures


def main(rendered, chart_dir, url, *config_renders):
    docs = [d for d in yaml.safe_load_all(open(rendered)) if d]
    rds = [d for d in docs if d.get("kind") == "RestDefinition"]
    cms = {(d["metadata"].get("namespace", ""), d["metadata"]["name"]): d for d in docs if d.get("kind") == "ConfigMap"}
    oas = {}
    for rd in rds:
        path = rd["spec"]["oasPath"]
        m = re.fullmatch(r"configmap://([^/]+)/([^/]+)/(.+)", path)
        if not m:
            sys.exit(f"{rd['metadata']['name']}: oasPath {path} is not a configmap:// path")
        ns, name, key = m.groups()
        cm = cms.get((ns, name)) or cms.get(("", name))
        if not cm or key not in cm.get("data", {}):
            sys.exit(f"{rd['metadata']['name']}: {path} has no matching ConfigMap/key in the render")
        oas[path] = cm["data"][key]

    req = json.dumps({"restDefinitions": rds, "oas": oas}).encode()
    with urllib.request.urlopen(urllib.request.Request(url, data=req, headers={"Content-Type": "application/json"}), timeout=120) as r:
        res = json.load(r)

    failures = []
    for e in res.get("errors") or []:
        line = f"{e.get('restDefinition')}: {e.get('field', '')}: {e.get('message')}"
        if e.get("severity") == "error":
            failures.append("generation error: " + line)
        else:
            print("warning:", line)
    for s in res.get("skippedSecuritySchemes") or []:
        print(f"info: {s.get('restDefinition')}: skipped security scheme {s.get('scheme')}")

    # 2. no verb query parameter in any generated spec, unless bound by an inQuery fieldMapping
    crds = {c["spec"]["names"]["kind"]: c for c in res.get("crds") or []}
    allow = yaml.safe_load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "render-check-allow.yaml"))) or {}
    for k, fields in allow.items():
        for f, why in fields.items():
            if not str(why).strip():
                failures.append(f"render-check-allow.yaml: {k}.{f} has no reason")
    for rd in rds:
        kind = rd["spec"]["resource"]["kind"]
        crd = crds.get(kind)
        if not crd:
            failures.append(f"{kind}: no CRD rendered")
            continue
        doc = yaml.safe_load(oas[rd["spec"]["oasPath"]])
        spec_fields = set()
        for v in crd["spec"]["versions"]:
            spec_fields |= set(v["schema"]["openAPIV3Schema"]["properties"]["spec"].get("properties", {}))
        params = doc.get("components", {}).get("parameters", {})
        for verb in rd["spec"]["resource"]["verbsDescription"]:
            op = doc["paths"][verb["path"]][verb["method"].lower()]
            bound = {fm["inQuery"] for fm in verb.get("fieldMapping") or [] if fm.get("inQuery")}
            bound |= set((allow.get(kind) or {}).keys())
            for p in op.get("parameters", []):
                if "$ref" in p:
                    p = params[p["$ref"].rsplit("/", 1)[1]]
                if p.get("in") != "query" or p["name"] in bound or p["name"] == "api-version":
                    continue
                if p["name"] in spec_fields:
                    failures.append(f"{kind}: query parameter '{p['name']}' of {verb['action']} is a spec field; "
                                    "add it to excludedSpecFields (before release: a later edit changes every live CRD) or bind it")

    # 3. kinds enum == guarded kinds
    schema = json.load(open(os.path.join(chart_dir, "values.schema.json")))
    enum = set(schema["properties"]["kinds"]["items"].get("enum", []))
    guarded = set()
    for fn in os.listdir(os.path.join(chart_dir, "templates")):
        guarded |= set(re.findall(r'kindEnabled" \(list \. "([A-Za-z]+)"\)', open(os.path.join(chart_dir, "templates", fn)).read()))
    rendered_kinds = {rd["spec"]["resource"]["kind"] for rd in rds}
    if enum != guarded:
        failures.append(f"values.schema.json kinds enum {sorted(enum)} != guarded kinds {sorted(guarded)}")
    if rendered_kinds != guarded:
        failures.append(f"rendered kinds {sorted(rendered_kinds)} != guarded kinds {sorted(guarded)}")

    # 4. config-chart output validates against the generated Configuration CRDs, for every sign-in method
    if config_renders:
        ccrds = {c["spec"]["names"]["kind"]: c for c in res.get("configurationCrds") or []}
        config_schema = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "config-chart", "values.schema.json")))
        renders = dict(r.split("=", 1) for r in config_renders)
        declared = config_schema["properties"]["authentication"]["enum"]
        if sorted(renders) != sorted(declared):
            failures.append(f"config-chart: renders given for {sorted(renders)}, but authentication allows {sorted(declared)}")
        for method, path in renders.items():
            objs = [d for d in yaml.safe_load_all(open(path)) if d]
            errs = check_config(objs, ccrds, method)
            failures += [f"config-chart, authentication={method}: {e}" for e in errs]
            if not errs:  # the controls plant one fault in a render that is right
                failures += check_config_controls(objs, ccrds, method)

    print(f"rendered {len(rds)} RestDefinitions -> {len(crds)} CRDs, {len(res.get('configurationCrds') or [])} Configuration CRDs")
    for f in failures:
        print("FAIL:", f)
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    if len(sys.argv) < 4 or any("=" not in a for a in sys.argv[4:]):
        sys.exit(__doc__)
    main(*sys.argv[1:])
