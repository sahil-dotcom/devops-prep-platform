#!/bin/sh
# One JSON Result per line on stdout, the same six ids on every run. Graded statically: the workflow never runs.
exec python3 -B - <<'PY'
import re
import sys
sys.path.insert(0, "/opt/cicd")
import yaml
from cicd import criterion, fail, glob_match, lint, load

WF = ".github/workflows/ci.yml"
MUST_RUN = ["app/app.py", "app/sub/x.py", WF]
EVENTS = ["push", "pull_request"]


@criterion("lint", "actionlint reports no problems")
def _():
    findings = lint(root=".")
    if findings:
        f = findings[0]
        fail(f["message"] + (f" (and {len(findings) - 1} more)" if len(findings) > 1 else ""), f["filepath"], f["line"])


def events():
    try:
        d = load(WF)
    except yaml.YAMLError:
        fail(f"{WF} is not valid YAML: see lint", WF)
    on = d.get("on") if isinstance(d, dict) else None
    if isinstance(on, str):
        return {on: None}
    if isinstance(on, list):
        return dict.fromkeys(on)
    if isinstance(on, dict):
        return on
    fail("the workflow has no on: section", WF)


def as_list(v):
    return [v] if isinstance(v, str) else list(v or [])


def starts(event, paths):
    """Whether `event` starts the workflow for a change to `paths` on main (a push to it, or a pull request into it)."""
    ev = events()
    if event not in ev:
        return False
    f = ev[event] or {}
    if "branches" in f:
        if not glob_match(as_list(f["branches"]), "main"):
            return False
    elif "branches-ignore" in f:
        if glob_match(as_list(f["branches-ignore"]), "main"):
            return False
    elif {"tags", "tags-ignore"} & f.keys():
        return False  # GitHub: with only tag filters, a branch push does not start the workflow
    if "paths" in f:
        return any(glob_match(as_list(f["paths"]), p) for p in paths)
    if "paths-ignore" in f:
        return not all(glob_match(as_list(f["paths-ignore"]), p) for p in paths)
    return True


def no_mix(a, b):
    for name, f in events().items():
        if isinstance(f, dict) and a in f and b in f:
            fail(f"on.{name} has both {a} and {b}; GitHub accepts only one of them per event", WF)


@criterion("branch-filter", "No event mixes branches with branches-ignore")
def _():
    no_mix("branches", "branches-ignore")


@criterion("path-filter", "No event mixes paths with paths-ignore")
def _():
    no_mix("paths", "paths-ignore")


@criterion("app-changes", "Changes under app/ and to the workflow start CI on both events")
def _():
    for event in EVENTS:
        for path in MUST_RUN:
            if not starts(event, [path]):
                fail(f"a change to {path} does not start CI on {event}" + (" (* stops at a slash)" if path == "app/sub/x.py" else ""), WF)


@criterion("docs-skipped", "A docs-only change starts no CI")
def _():
    for event in EVENTS:
        if starts(event, ["docs/readme.md"]):
            fail(f"a change to docs/readme.md alone starts CI on {event}", WF)


DOW = r"[0-7]|(?i:sun|mon|tue|wed|thu|fri|sat)"


@criterion("schedule", "Exactly one schedule, running once a week")
def _():
    crons = [s.get("cron") if isinstance(s, dict) else None for s in as_list(events().get("schedule"))]
    if len(crons) != 1:
        fail(f"on.schedule has {len(crons)} entries; give it exactly one cron", WF)
    fields = str(crons[0]).split()
    if not (len(fields) == 5 and fields[0].isdigit() and fields[1].isdigit() and fields[2:4] == ["*", "*"]
            and re.fullmatch(DOW, fields[4])):
        fail(f"cron '{crons[0]}' does not run once a week: give a single minute, hour and day of the week, such as '17 3 * * 1'", WF)
PY
