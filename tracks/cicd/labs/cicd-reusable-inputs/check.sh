#!/bin/sh
# One JSON Result per line on stdout, the same five ids on every run. Graded statically: the workflows never run.
exec python3 -B - <<'PY'
import re
import sys
sys.path.insert(0, "/opt/cicd")
import yaml
from cicd import criterion, fail, lint, load

CALLER, CALLEE = ".github/workflows/ci.yml", ".github/workflows/python-ci.yml"


@criterion("lint", "actionlint reports no problems")
def _():
    # lint() supplies the .git folder actionlint needs to check the caller's with: against the callee's inputs.
    findings = lint(root=".")
    if findings:
        f = findings[0]
        fail(f["message"] + (f" (and {len(findings) - 1} more)" if len(findings) > 1 else ""), f["filepath"], f["line"])


def doc(path):
    try:
        d = load(path)
    except FileNotFoundError:
        fail(f"{path} does not exist", path)
    except yaml.YAMLError:
        fail(f"{path} is not valid YAML: see lint", path)
    if not isinstance(d, dict):
        fail(f"{path} holds no workflow yet", path)
    return d


def jobs(path):
    j = doc(path).get("jobs")
    if not isinstance(j, dict) or not j:
        fail(f"{path} has no jobs", path)
    return {name: job for name, job in j.items() if isinstance(job, dict)}


def strings(node):
    """Every string in a parsed YAML tree."""
    if isinstance(node, str):
        yield node
    elif isinstance(node, dict):
        for v in node.values():
            yield from strings(v)
    elif isinstance(node, list):
        for v in node:
            yield from strings(v)


def runs_tests(path):
    steps = [s for job in jobs(path).values() for s in job.get("steps") or [] if isinstance(s, dict)]
    return any("-m unittest" in str(s.get("run", "")) for s in steps)


@criterion("callee-inputs", "python-ci.yml takes python-version (string, required) and run-lint (boolean, default true)")
def _():
    on = doc(CALLEE).get("on")
    on = {on: None} if isinstance(on, str) else dict.fromkeys(on) if isinstance(on, list) else on if isinstance(on, dict) else {}
    if "workflow_call" not in on:
        fail("python-ci.yml does not start on workflow_call, so no workflow can call it", CALLEE)
    inputs = (on["workflow_call"] or {}).get("inputs") or {}
    pv, rl = inputs.get("python-version"), inputs.get("run-lint")
    if not isinstance(pv, dict):
        fail("workflow_call declares no python-version input", CALLEE)
    if pv.get("type") != "string" or pv.get("required") is not True:
        fail("python-version needs type: string and required: true", CALLEE)
    if not isinstance(rl, dict):
        fail("workflow_call declares no run-lint input", CALLEE)
    if rl.get("type") != "boolean" or rl.get("default") is not True:
        fail("run-lint needs type: boolean and default: true", CALLEE)


@criterion("callee-uses-inputs", "python-ci.yml uses both inputs")
def _():
    text = list(strings(jobs(CALLEE)))
    for name in ("python-version", "run-lint"):
        # inputs.<name>, not followed by more of a name: inputs.python-version-x is another input.
        if not any(re.search(rf"\binputs\.{name}(?![\w-])", s) for s in text):
            fail(f"no job in python-ci.yml reads inputs.{name}", CALLEE)


@criterion("caller-calls", "ci.yml calls python-ci.yml with python-version")
def _():
    calls = [(n, j) for n, j in jobs(CALLER).items() if j.get("uses") == "./" + CALLEE]
    if not calls:
        fail(f"no job in ci.yml has uses: ./{CALLEE}", CALLER)
    name, job = calls[0]
    if {"runs-on", "steps"} & job.keys():
        fail(f"job {name} calls a reusable workflow, so it cannot have runs-on or steps", CALLER)
    if not (job.get("with") or {}).get("python-version"):
        fail(f"job {name} passes no python-version under with:", CALLER)


@criterion("no-duplicate", "The tests run in python-ci.yml, not in ci.yml")
def _():
    if runs_tests(CALLER):
        fail("ci.yml still has a step that runs the unit tests: the job moved to python-ci.yml", CALLER)
    if not runs_tests(CALLEE):
        fail("no step in python-ci.yml runs the unit tests (python -m unittest discover -s app)", CALLEE)
PY
