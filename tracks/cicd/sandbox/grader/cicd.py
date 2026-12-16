"""The CI/CD Track's shared grader library, installed as /opt/cicd/cicd.py. Every Lab's check.sh imports it."""
import json
import os
import shutil
import subprocess
import tempfile

import yaml


def result(id, title, pass_, message=None, file=None, line=None):
    """Print one Result line, the check contract's shape."""
    r = {"id": id, "title": title, "pass": bool(pass_)}
    r.update({k: v for k, v in (("message", message), ("file", file), ("line", line)) if v is not None})
    print(json.dumps(r), flush=True)


class Fail(Exception):
    def __init__(self, message, file=None, line=None):
        super().__init__(message)
        self.file, self.line = file, line


def fail(message, file=None, line=None):
    """Fail the running criterion with this message, and optionally where."""
    raise Fail(message, file, line)


def criterion(id, title):
    """
    Decorator: run the check now and print its Result. It passes when the check returns and fails on fail() or any
    exception (an unreadable file, a missing key), so every run prints the same ids.
    """
    def run(check):
        try:
            check()
        except Fail as e:
            result(id, title, False, str(e), e.file, e.line)
        except Exception as e:
            result(id, title, False, f"{type(e).__name__}: {e}")
        else:
            result(id, title, True)
        return check
    return run


def load(path):
    """A workflow as Python data. PyYAML reads the key `on` as the boolean True, so it is mapped back."""
    with open(path) as f:
        doc = yaml.safe_load(f)
    if isinstance(doc, dict) and True in doc:
        doc["on"] = doc.pop(True)
    return doc


def lint(paths=(), root="/lab"):
    """
    actionlint's findings for `paths` (repo paths; none means every workflow), as dicts with message, filepath, line, column and kind.
    It runs on a copy of root/.github in a temporary folder with an empty .git: without one actionlint finds no project, or
    silently skips the caller checks of local reusable workflows, and the Learner may have deleted /lab/.git.
    """
    tmp = tempfile.mkdtemp()
    try:
        os.mkdir(os.path.join(tmp, ".git"))
        if os.path.isdir(os.path.join(root, ".github")):
            shutil.copytree(os.path.join(root, ".github"), os.path.join(tmp, ".github"))
        p = subprocess.run(["actionlint", "-shellcheck=", "-pyflakes=", "-format", "{{json .}}", *paths],
                           cwd=tmp, capture_output=True, text=True, timeout=60)
        if p.returncode not in (0, 1):  # 2 and 3 are bad options or no workflows to lint, with no JSON
            raise RuntimeError(f"actionlint failed: {(p.stderr or p.stdout).strip().replace(tmp + os.sep, '')}")
        findings = json.loads(p.stdout or "[]")
        for f in findings:
            f["message"] = f["message"].replace(tmp + os.sep, "").replace(tmp, ".")
        return findings
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


# GITHUB_TOKEN scopes, as actionlint 1.7.12 lists them.
SCOPES = ("actions", "artifact-metadata", "attestations", "checks", "contents", "deployments", "discussions", "id-token",
          "issues", "models", "packages", "pages", "pull-requests", "repository-projects", "security-events", "statuses")


def job_permissions(doc, job):
    """
    The permissions job `job` ends up with, as {scope: read | write | none} over every scope, or None when neither the job
    nor the workflow sets any (the repository default applies). A job block applies instead of the workflow block; any
    listed scope sets the unlisted ones to none; read-all, write-all and {} expand.
    """
    block = doc["jobs"][job].get("permissions", doc.get("permissions"))
    if block is None:
        return None
    if block in ("read-all", "write-all"):
        return dict.fromkeys(SCOPES, block[:-4])
    if not isinstance(block, dict):
        raise ValueError(f"permissions: {block} is not read-all, write-all or a map of scopes")
    return {s: block.get(s, "none") for s in SCOPES}


def uses_refs(doc):
    """
    Every `uses:` of a workflow (job and step level) or a composite action (runs.steps), in file order, as dicts with
    uses, job (None in an action), step (1-based, None for a job that calls a reusable workflow) and with ({} if none).
    """
    def steps(job, items):
        return [{"uses": s["uses"], "job": job, "step": i, "with": s.get("with") or {}}
                for i, s in enumerate(items or [], 1) if isinstance(s, dict) and "uses" in s]
    if isinstance(doc.get("runs"), dict):
        return steps(None, doc["runs"].get("steps"))
    refs = []
    for name, job in (doc.get("jobs") or {}).items():
        if not isinstance(job, dict):
            continue
        if "uses" in job:
            refs.append({"uses": job["uses"], "job": name, "step": None, "with": job.get("with") or {}})
        refs += steps(name, job.get("steps"))
    return refs
