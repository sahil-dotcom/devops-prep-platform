#!/bin/sh
# One JSON Result per line on stdout, the same five ids on every run. Graded statically: the workflow never runs.
exec python3 -B - <<'PY'
from cicd import criterion, fail, glob_match, lint_criterion, load_or_fail, runs_app_tests

WF = ".github/workflows/ci.yml"


lint_criterion()


def doc():
    d = load_or_fail(WF)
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
    listed = lambda key: [push[key]] if isinstance(push[key], str) else list(push[key] or [])
    if "branches" in push:
        runs = glob_match(listed("branches"), "main")
    elif "branches-ignore" in push:
        runs = not glob_match(listed("branches-ignore"), "main")
    else:
        runs = not {"tags", "tags-ignore"} & push.keys()  # GitHub: with only tag filters, a branch push does not start it
    if not runs:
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
    if not any(runs_app_tests(r) for r in runs):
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
