#!/bin/sh
# One JSON Result per line on stdout, the same four ids on every run. Graded statically: the workflows never run.
exec python3 -B - <<'PY'
import re
import sys
sys.path.insert(0, "/opt/cicd")
import yaml
from cicd import criterion, fail, lint, load

CALLER, CALLEE = ".github/workflows/ci.yml", ".github/workflows/build.yml"


@criterion("lint", "actionlint reports no problems")
def _():
    # lint() supplies the .git folder actionlint needs to type needs.build.outputs from the callee's outputs.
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
    if not isinstance(d, dict) or not isinstance(d.get("jobs"), dict):
        fail(f"{path} has no jobs", path)
    return d


def expr(value, pattern):
    """The match of `pattern` as the whole of the ${{ }} expression `value`, or None."""
    return re.fullmatch(r"\$\{\{\s*" + pattern + r"\s*\}\}", str(value or "").strip())


def tag_jobs():
    """The callee's jobs whose outputs.tag is a step output tag of one of their own steps."""
    out = []
    for name, job in doc(CALLEE)["jobs"].items():
        if not isinstance(job, dict):
            continue
        m = expr((job.get("outputs") or {}).get("tag"), r"steps\.([\w-]+)\.outputs\.tag")
        if m and any(isinstance(s, dict) and s.get("id") == m.group(1) for s in job.get("steps") or []):
            out.append(name)
    return out


@criterion("job-output", "A job in build.yml exposes the step's tag as its output tag")
def _():
    if not tag_jobs():
        fail("no job in build.yml has outputs: tag: ${{ steps.tag.outputs.tag }}", CALLEE)


@criterion("workflow-output", "build.yml's workflow output image-tag maps to that job output")
def _():
    on = doc(CALLEE).get("on")
    wc = (on.get("workflow_call") if isinstance(on, dict) else None) or {}
    out = (wc.get("outputs") or {}).get("image-tag")
    if not isinstance(out, dict):
        fail("on.workflow_call declares no output image-tag", CALLEE)
    m = expr(out.get("value"), r"jobs\.([\w-]+)\.outputs\.tag")
    if not m:
        fail("output image-tag needs value: ${{ jobs.<job>.outputs.tag }}", CALLEE)
    if m.group(1) not in tag_jobs():
        fail(f"image-tag reads jobs.{m.group(1)}.outputs.tag, but job {m.group(1)} exposes no step's tag as tag", CALLEE)


@criterion("caller-reads", "deploy needs build and reads needs.build.outputs.image-tag")
def _():
    jobs = doc(CALLER)["jobs"]
    if not isinstance(jobs.get("build"), dict) or jobs["build"].get("uses") != "./" + CALLEE:
        fail(f"job build in ci.yml no longer calls ./{CALLEE}", CALLER)
    deploy = jobs.get("deploy")
    if not isinstance(deploy, dict):
        fail("there is no job deploy", CALLER)
    needs = deploy.get("needs")
    if "build" not in ([needs] if isinstance(needs, str) else needs or []):
        fail("job deploy does not need build, so it cannot read its outputs", CALLER)
    if not re.search(r"\bneeds\.build\.outputs\.image-tag(?![\w-])", str(deploy.get("steps"))):
        fail("no step of deploy reads needs.build.outputs.image-tag", CALLER)
PY
