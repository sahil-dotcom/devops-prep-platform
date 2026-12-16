#!/bin/sh
# One JSON Result per line on stdout, the same six ids on every run. Graded statically: the workflows never run.
exec python3 -B - <<'PY'
import glob
import re
import sys
sys.path.insert(0, "/opt/cicd")
import yaml
from cicd import criterion, fail, job_permissions, lint, load

PRIVILEGED = {"pull_request_target", "workflow_run"}
# Expressions a PR author controls (actionlint's untrusted inputs that matter here), and refs that point at the PR's code.
UNTRUSTED = re.compile(r"github\.event\.pull_request\.(title|body|head\.ref|head\.label)|github\.head_ref"
                       r"|github\.event\.workflow_run\.(head_branch|display_title|head_commit\.message)")
PR_HEAD = re.compile(r"github\.event\.pull_request\.head|github\.event\.workflow_run\.head|github\.head_ref|refs/pull/")


@criterion("lint", "actionlint reports no problems")
def _():
    findings = lint(root=".")
    if findings:
        f = findings[0]
        fail(f["message"] + (f" (and {len(findings) - 1} more)" if len(findings) > 1 else ""), f["filepath"], f["line"])


def workflows():
    """Every workflow as (path, doc, its events), skipping files that hold no workflow yet."""
    out = []
    for path in sorted(glob.glob(".github/workflows/*.y*ml")):
        try:
            d = load(path)
        except yaml.YAMLError:
            fail(f"{path} is not valid YAML: see lint", path)
        if not isinstance(d, dict) or not isinstance(d.get("jobs"), dict):
            continue
        on = d.get("on")
        events = {on} if isinstance(on, str) else set(on) if isinstance(on, (list, dict)) else set()
        out.append((path, d, events))
    return out


def steps(d):
    """Every step as (job, step)."""
    return [(name, s) for name, job in d["jobs"].items() if isinstance(job, dict)
            for s in job.get("steps") or [] if isinstance(s, dict)]


def is_checkout(s):
    return str(s.get("uses", "")).startswith("actions/checkout@")


def runs_tests(d):
    return any("-m unittest" in str(s.get("run", "")) for _, s in steps(d))


def commenting():
    """The workflows with a step that runs gh pr comment, as (path, doc, events, job)."""
    return [(p, d, e, j) for p, d, e in workflows() for j, s in steps(d) if "gh pr comment" in str(s.get("run", ""))]


def writes(d, job):
    perms = job_permissions(d, job)
    return None if perms is None else sorted(s for s, v in perms.items() if v == "write")


@criterion("untrusted-unprivileged", "PR code runs only on pull_request, with no write permission")
def _():
    pr_code = [(p, d, e) for p, d, e in workflows() if runs_tests(d)]
    if not pr_code:
        fail("no workflow runs the unit tests (python -m unittest discover -s app) any more")
    for path, d, events in pr_code:
        if events & PRIVILEGED:
            fail(f"{path} runs the tests on {', '.join(sorted(events & PRIVILEGED))}, which runs with the base repo's "
                 "secrets and a write token: run PR code on pull_request", path)
        if "pull_request" not in events:
            fail(f"{path} runs the tests but does not run on pull_request", path)
        for job in d["jobs"]:
            w = writes(d, job)
            if w is None:
                fail(f"job {job} in {path} sets no permissions, so it gets the repository default, which can be write", path)
            if w:
                fail(f"job {job} in {path} runs PR code and can write {', '.join(w)}", path)


@criterion("no-pr-head-checkout", "Nothing on pull_request_target or workflow_run checks out the PR's code")
def _():
    for path, d, events in workflows():
        if not events & PRIVILEGED:
            continue
        for job, s in steps(d):
            w = s.get("with") or {}
            if is_checkout(s) and any(PR_HEAD.search(str(w.get(k, ""))) for k in ("ref", "repository")):
                fail(f"job {job} in {path} runs on {', '.join(sorted(events & PRIVILEGED))} and checks out the PR head", path)


@criterion("privileged-minimal", "The commenting workflow runs on workflow_run and can write pull requests and nothing else")
def _():
    found = commenting()
    if not found:
        fail("no workflow posts the comment with gh pr comment any more")
    for path, d, events, job in found:
        if "workflow_run" not in events:
            fail(f"{path} posts the comment but does not run on workflow_run, after the PR workflow", path)
        perms = job_permissions(d, job) or {}
        if perms.get("pull-requests") != "write":
            fail(f"job {job} in {path} posts the comment but does not get pull-requests: write", path)
        extra = [s for s in writes(d, job) if s != "pull-requests"]
        if extra:
            fail(f"job {job} in {path} can also write {', '.join(extra)}, which it never uses", path)


@criterion("downloads-results", "The commenting workflow downloads the PR run's results with actions: read")
def _():
    found = [c for c in commenting() if "workflow_run" in c[2]]
    if not found:
        fail("no workflow on workflow_run posts the comment yet")
    for path, d, _, job in found:
        dl = [s for j, s in steps(d) if j == job and str(s.get("uses", "")).startswith("actions/download-artifact@")]
        if not dl:
            fail(f"job {job} in {path} does not download the results artifact with actions/download-artifact", path)
        w = dl[0].get("with") or {}
        if "github.event.workflow_run.id" not in str(w.get("run-id", "")):
            fail(f"the download in {path} needs run-id: ${{{{ github.event.workflow_run.id }}}}, or it looks in its own run", path)
        if not w.get("github-token"):
            fail(f"the download in {path} needs a github-token to read another run's artifacts", path)
        if (job_permissions(d, job) or {}).get("actions") not in ("read", "write"):
            fail(f"job {job} in {path} needs actions: read to download another run's artifacts", path)
    if not any(str(s.get("uses", "")).startswith("actions/upload-artifact@") for p, d, e in workflows()
               if "pull_request" in e and runs_tests(d) for _, s in steps(d)):
        fail("the PR workflow does not upload its results with actions/upload-artifact, so there is nothing to download")


@criterion("no-inline-untrusted", "No PR title, body or branch name is written into a run: script")
def _():
    for path, d, _ in workflows():
        for job, s in steps(d):
            for expr in re.findall(r"\$\{\{(.*?)\}\}", str(s.get("run", "")), re.S):
                m = UNTRUSTED.search(expr)
                if m:
                    fail(f"job {job} in {path} puts {m.group(0)} straight into run:; pass it through env: instead", path)
PY
