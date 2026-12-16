#!/bin/sh
# One JSON Result per line on stdout, the same five ids on every run. Graded statically: the workflow never runs.
exec python3 -B - <<'PY'
import sys
sys.path.insert(0, "/opt/cicd")
import yaml
from cicd import criterion, fail, lint, load

WF = ".github/workflows/ci.yml"


@criterion("lint", "actionlint reports no problems")
def _():
    findings = lint(root=".")
    if findings:
        f = findings[0]
        fail(f["message"] + (f" (and {len(findings) - 1} more)" if len(findings) > 1 else ""), f["filepath"], f["line"])


def doc():
    try:
        d = load(WF)
    except yaml.YAMLError:
        fail(f"{WF} is not valid YAML: see lint", WF)
    if not isinstance(d, dict):
        fail(f"{WF} holds no workflow yet", WF)
    return d


def events():
    on = doc().get("on")
    if isinstance(on, str):
        return {on: None}
    if isinstance(on, list):
        return dict.fromkeys(on)
    if isinstance(on, dict):
        return on
    fail("the workflow has no on: section", WF)


def step_jobs():
    """The jobs that run steps (a job that calls a reusable workflow has none)."""
    jobs = doc().get("jobs")
    if not isinstance(jobs, dict) or not jobs:
        fail("the workflow has no jobs", WF)
    return [(name, job) for name, job in jobs.items() if isinstance(job, dict) and "uses" not in job]


@criterion("triggers", "Runs on pull requests and on pushes to main")
def _():
    ev = events()
    if "pull_request" not in ev:
        fail("on: has no pull_request event", WF)
    if "push" not in ev:
        fail("on: has no push event", WF)
    push = ev["push"] or {}
    # GitHub: with only tag filters, or only a branch filter, a push of the other kind does not start the workflow.
    # shortcut: branch filters match main by exact name, * or ** only; use glob_match once the library has it.
    if "branches" not in push and not {"branches-ignore", "tags", "tags-ignore"} & push.keys():
        return
    if "branches-ignore" in push and "branches" not in push and "main" not in push["branches-ignore"] and not {"tags", "tags-ignore"} & push.keys():
        return
    branches = push.get("branches") or []
    if not {"main", "*", "**"} & set([branches] if isinstance(branches, str) else branches):
        fail("push: does not run for main: list it under branches", WF)


@criterion("checkout-first", "Every job checks out the code first")
def _():
    for name, job in step_jobs():
        steps = job.get("steps") or [{}]
        if not str(steps[0].get("uses", "")).startswith("actions/checkout@"):
            fail(f"the first step of job {name} is not actions/checkout", WF)


@criterion("runs-tests", "A step runs the unit tests")
def _():
    runs = [str(s.get("run", "")) for _, job in step_jobs() for s in job.get("steps") or [] if isinstance(s, dict)]
    if not any("-m unittest" in r for r in runs):
        fail("no run: step runs the unit tests (python -m unittest discover -s app)", WF)


@criterion("timeout", "Every job stops after at most 30 minutes")
def _():
    for name, job in step_jobs():
        t = job.get("timeout-minutes")
        if t is None:
            fail(f"job {name} has no timeout-minutes, so a hung run goes on for 6 hours", WF)
        if isinstance(t, bool) or not isinstance(t, (int, float)) or not 0 < t <= 30:
            fail(f"job {name} has timeout-minutes: {t}; set a number from 1 to 30", WF)
PY
