#!/bin/sh
# One JSON Result per line on stdout, the same five ids on every run. Graded statically: the workflow never runs.
exec python3 -B - <<'PY'
from cicd import criterion, fail, job_permissions, lint_criterion, load_or_fail

WF = ".github/workflows/ci.yml"


lint_criterion()


def doc():
    d = load_or_fail(WF)
    if not isinstance(d, dict) or not isinstance(d.get("jobs"), dict):
        fail(f"{WF} has no jobs", WF)
    return d


@criterion("no-write-all", "No permissions: write-all anywhere")
def _():
    d = doc()
    if d.get("permissions") == "write-all":
        fail("the workflow still sets permissions: write-all", WF)
    for name, job in d["jobs"].items():
        if isinstance(job, dict) and job.get("permissions") == "write-all":
            fail(f"job {name} sets permissions: write-all", WF)


def scoped(job, needs):
    """Job `job` ends up with exactly `needs` ({scope: read | write}) and no other write."""
    d = doc()
    if job not in d["jobs"]:
        fail(f"there is no job {job}", WF)
    perms = job_permissions(d, job)
    if perms is None:
        fail(f"job {job} sets no permissions and neither does the workflow, so it gets the repository default, which can be write", WF)
    for scope, level in needs.items():
        if perms[scope] != level:
            fail(f"job {job} gets {scope}: {perms[scope]}; it needs {scope}: {level}", WF)
    extra = sorted(s for s, v in perms.items() if v == "write" and s not in needs)
    if extra:
        named = ", ".join(extra) if len(extra) <= 3 else f"{len(extra)} more scopes ({', '.join(extra[:3])}, ...)"
        fail(f"job {job} can also write {named}, which it never uses", WF)


@criterion("test-read-only", "Job test can only read the code")
def _():
    scoped("test", {"contents": "read"})


@criterion("comment-scope", "Job comment can write pull requests and nothing else")
def _():
    scoped("comment", {"pull-requests": "write"})


@criterion("release-scope", "Job release can write contents and nothing else")
def _():
    scoped("release", {"contents": "write"})
PY
