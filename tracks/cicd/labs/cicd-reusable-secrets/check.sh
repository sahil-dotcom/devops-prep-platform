#!/bin/sh
# One JSON Result per line on stdout, the same six ids on every run. Graded statically: the workflows never run.
exec python3 -B - <<'PY'
import re
import sys
sys.path.insert(0, "/opt/cicd")
import yaml
from cicd import criterion, fail, job_permissions, lint, load

CALLER, CALLEE = ".github/workflows/release.yml", ".github/workflows/publish.yml"


@criterion("lint", "actionlint reports no problems")
def _():
    # lint() supplies the .git folder actionlint needs to check the caller's secrets: and with: against the callee.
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


def call():
    """The caller's job that calls publish.yml, as (name, job)."""
    for name, job in doc(CALLER)["jobs"].items():
        if isinstance(job, dict) and job.get("uses") == "./" + CALLEE:
            return name, job
    fail(f"no job in release.yml has uses: ./{CALLEE}", CALLER)


def workflow_call():
    on = doc(CALLEE).get("on")
    on = {on: None} if isinstance(on, str) else dict.fromkeys(on) if isinstance(on, list) else on if isinstance(on, dict) else {}
    if "workflow_call" not in on:
        fail("publish.yml does not start on workflow_call", CALLEE)
    return on["workflow_call"] or {}


def reads(path, ref):
    """Whether any job of `path` reads `ref` (a context property such as secrets.x), not followed by more of a name."""
    return any(re.search(rf"\b{re.escape(ref)}(?![\w-])", s, re.I) for s in strings(doc(path)["jobs"]))


@criterion("no-inherit", "No job passes secrets: inherit")
def _():
    for path in (CALLER, CALLEE):
        for name, job in doc(path)["jobs"].items():
            if isinstance(job, dict) and job.get("secrets") == "inherit":
                fail(f"job {name} in {path} passes secrets: inherit, so the callee can read every secret the caller can", path)


@criterion("secret-declared", "publish.yml declares a required registry_token secret and a registry input, and uses them")
def _():
    wc = workflow_call()
    secret = (wc.get("secrets") or {}).get("registry_token")
    if not isinstance(secret, dict) or secret.get("required") is not True:
        fail("workflow_call needs secrets: registry_token: {required: true}", CALLEE)
    registry = (wc.get("inputs") or {}).get("registry")
    if not isinstance(registry, dict) or registry.get("type") != "string":
        fail("workflow_call needs an input registry of type string", CALLEE)
    if not reads(CALLEE, "secrets.registry_token"):
        fail("publish.yml declares registry_token but never reads secrets.registry_token", CALLEE)


@criterion("caller-passes", "release.yml passes exactly registry_token and registry")
def _():
    name, job = call()
    secrets = job.get("secrets")
    if not isinstance(secrets, dict) or set(secrets) != {"registry_token"}:
        fail(f"job {name} must pass exactly one secret, registry_token", CALLER)
    if not re.fullmatch(r"\$\{\{\s*secrets\.REGISTRY_TOKEN\s*\}\}", str(secrets["registry_token"]).strip()):
        fail(f"job {name} must pass registry_token: ${{{{ secrets.REGISTRY_TOKEN }}}}", CALLER)
    w = job.get("with")
    if not isinstance(w, dict) or set(w) != {"registry"} or not w["registry"]:
        fail(f"job {name} must pass exactly one input, registry, with the registry host", CALLER)


@criterion("no-caller-env", "publish.yml takes the registry from its input, not from the caller's env")
def _():
    if reads(CALLEE, "env.REGISTRY"):
        fail("publish.yml still reads env.REGISTRY: a called workflow never sees the caller's workflow-level env", CALLEE)
    if not reads(CALLEE, "inputs.registry"):
        fail("publish.yml never reads inputs.registry", CALLEE)


@criterion("caller-permissions", "The calling job gets exactly contents: read and packages: write")
def _():
    name, _ = call()
    perms = job_permissions(doc(CALLER), name)
    if perms is None:
        fail(f"job {name} sets no permissions and neither does the workflow, so the callee gets the repository default", CALLER)
    granted = {s: v for s, v in perms.items() if v != "none"}
    if granted != {"contents": "read", "packages": "write"}:
        fail(f"job {name} gets {', '.join(f'{s}: {v}' for s, v in sorted(granted.items())) or 'nothing'}; "
             "it needs exactly contents: read and packages: write", CALLER)
PY
