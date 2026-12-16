#!/bin/sh
# One JSON Result per line on stdout, the same five ids on every run. Graded statically: the workflow never runs.
exec python3 -B - <<'PY'
import json
import sys
sys.path.insert(0, "/opt/cicd")
import yaml
from cicd import criterion, fail, lint, load, uses_refs

WF = ".github/workflows/ci.yml"
ACTION = ".github/actions/setup-app/action.yml"
JOBS = ("test", "compile", "smoke")


@criterion("lint", "actionlint reports no problems")
def _():
    findings = lint(root=".")
    if findings:
        f = findings[0]
        fail(f["message"] + (f" (and {len(findings) - 1} more)" if len(findings) > 1 else ""), f["filepath"], f["line"])


def doc(path):
    try:
        d = load(path)
    except yaml.YAMLError:
        fail(f"{path} is not valid YAML: see lint", path)
    if not isinstance(d, dict):
        fail(f"{path} is still empty", path)
    return d


def action_steps():
    runs = doc(ACTION).get("runs")
    steps = runs.get("steps") if isinstance(runs, dict) else None
    if not isinstance(steps, list) or not steps:
        fail("the action has no runs.steps", ACTION)
    return steps


@criterion("action-metadata", "action.yml is a composite action with a name and a description")
def _():
    d = doc(ACTION)
    for key in ("name", "description"):
        if not isinstance(d.get(key), str) or not d[key].strip():
            fail(f"the action has no {key}: GitHub requires one", ACTION)
    runs = d.get("runs")
    if not isinstance(runs, dict) or runs.get("using") != "composite":
        fail("runs.using is not composite", ACTION)


@criterion("shell-on-run", "Every run step of the action sets its shell")
def _():
    for i, s in enumerate(action_steps(), 1):
        if isinstance(s, dict) and "run" in s and not s.get("shell"):
            fail(f"step {i} of the action has run: but no shell:, which composite actions require", ACTION)


@criterion("input-default", "An optional python-version input defaults to 3.12 and is used")
def _():
    inputs = doc(ACTION).get("inputs") or {}
    i = inputs.get("python-version") if isinstance(inputs, dict) else None
    if not isinstance(i, dict):
        fail("the action has no python-version input", ACTION)
    if i.get("required") is True:
        fail("python-version is required; make it optional, with a default", ACTION)
    if str(i.get("default")) != "3.12":
        fail(f"python-version defaults to {i.get('default')!r}, not \"3.12\"", ACTION)
    if "inputs.python-version" not in json.dumps(action_steps()):
        fail("no step of the action reads ${{ inputs.python-version }}", ACTION)


@criterion("used-everywhere", "All three jobs call the action after checkout, and the copied steps are gone")
def _():
    d = doc(WF)
    jobs = d.get("jobs") if isinstance(d.get("jobs"), dict) else {}
    refs = uses_refs(d)
    for name in JOBS:
        if not isinstance(jobs.get(name), dict):
            fail(f"there is no job {name}", WF)
        mine = [r for r in refs if r["job"] == name and r["step"]]
        checkout = [r["step"] for r in mine if str(r["uses"]).startswith("actions/checkout@")]
        action = [r["step"] for r in mine if str(r["uses"]).rstrip("/") == "./.github/actions/setup-app"]
        if not action:
            fail(f"job {name} does not use ./.github/actions/setup-app", WF)
        if not checkout or checkout[0] > action[0]:
            fail(f"job {name} uses the action before actions/checkout, when the action's files are not there yet", WF)
        if any(str(r["uses"]).startswith("actions/setup-python@") for r in mine):
            fail(f"job {name} still runs actions/setup-python itself", WF)
        if any("pip install" in str(s.get("run", "")) for s in jobs[name].get("steps") or [] if isinstance(s, dict)):
            fail(f"job {name} still runs pip install itself", WF)
PY
