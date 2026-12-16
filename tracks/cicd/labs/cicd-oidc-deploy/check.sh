#!/bin/sh
# One JSON Result per line on stdout, the same six ids on every run. Graded statically: nothing runs and AWS is never called.
exec python3 -B - <<'PY'
import json
import re
import sys
sys.path.insert(0, "/opt/cicd")
import yaml
from cicd import criterion, fail, job_permissions, lint, load

WF, POLICY = ".github/workflows/deploy.yml", "trust-policy.json"
ROLE = "arn:aws:iam::123456789012:role/gha-deploy"
TOKEN = "token.actions.githubusercontent.com"
# The name-based subject the Lab assumes, or the ID-based one of repos with immutable subject claims.
SUBJECT = re.compile(r"repo:example-org(/example-app|@\d+/example-app@\d+):environment:production")
STATIC = re.compile(r"aws[-_]access[-_]key[-_]id|aws[-_]secret[-_]access[-_]key|aws[-_]session[-_]token", re.I)
MAIN = re.compile(r"github\.ref\s*==\s*['\"]refs/heads/main['\"]|github\.ref_name\s*==\s*['\"]main['\"]")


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
    if not isinstance(d, dict) or not isinstance(d.get("jobs"), dict):
        fail(f"{WF} has no jobs", WF)
    return d


def deploy():
    job = doc()["jobs"].get("deploy")
    if not isinstance(job, dict):
        fail("there is no job deploy", WF)
    return job


def texts(node):
    """Every key and string in a parsed YAML tree."""
    if isinstance(node, str):
        yield node
    elif isinstance(node, dict):
        for k, v in node.items():
            yield str(k)
            yield from texts(v)
    elif isinstance(node, list):
        for v in node:
            yield from texts(v)


@criterion("no-static-keys", "No long-lived AWS keys anywhere in the workflow")
def _():
    for t in texts(doc()):
        m = STATIC.search(t)
        if m:
            fail(f"the workflow still uses {m.group(0)}: OIDC needs no stored AWS keys", WF)


@criterion("id-token-scoped", "Only deploy can request an OIDC token, with contents: read and no other write")
def _():
    d = doc()
    deploy()
    for name in d["jobs"]:
        perms = job_permissions(d, name)
        if name != "deploy":
            if perms and perms["id-token"] == "write":
                fail(f"job {name} gets id-token: write, so it can request a token for the role too", WF)
            continue
        if perms is None:
            fail("job deploy sets no permissions and neither does the workflow, so it cannot request an OIDC token", WF)
        for scope, level in (("id-token", "write"), ("contents", "read")):
            if perms[scope] != level:
                fail(f"job deploy gets {scope}: {perms[scope]}; it needs {scope}: {level}", WF)
        extra = sorted(s for s, v in perms.items() if v == "write" and s != "id-token")
        if extra:
            fail(f"job deploy can also write {', '.join(extra[:3])}{', ...' if len(extra) > 3 else ''}, which it never uses", WF)


@criterion("role-assumed", "deploy assumes the role with configure-aws-credentials")
def _():
    steps = [s for s in deploy().get("steps") or []
             if isinstance(s, dict) and str(s.get("uses", "")).startswith("aws-actions/configure-aws-credentials@")]
    if not steps:
        fail("job deploy has no aws-actions/configure-aws-credentials step", WF)
    w = steps[0].get("with") or {}
    if w.get("role-to-assume") != ROLE:
        fail(f"configure-aws-credentials needs role-to-assume: {ROLE}", WF)
    if not w.get("aws-region"):
        fail("configure-aws-credentials needs an aws-region", WF)


@criterion("gated", "deploy uses the production environment, needs test and runs only on main")
def _():
    d, job = doc(), deploy()
    env = job.get("environment")
    if (env.get("name") if isinstance(env, dict) else env) != "production":
        fail("job deploy does not use the production environment", WF)
    needs = job.get("needs")
    if "test" not in ([needs] if isinstance(needs, str) else needs or []):
        fail("job deploy does not need test, so it can deploy code whose tests failed", WF)
    on = d.get("on")
    main_only = isinstance(on, dict) and list(on) == ["push"] and (on["push"] or {}).get("branches") == ["main"]
    if not main_only and not MAIN.search(str(job.get("if", ""))):
        fail("job deploy also runs on pull requests: give it if: github.ref == 'refs/heads/main'", WF)


@criterion("trust-policy", "The trust policy lets only this repo's production environment assume the role")
def _():
    try:
        with open(POLICY) as f:
            policy = json.load(f)
    except json.JSONDecodeError as e:
        fail(f"{POLICY} is not valid JSON: {e}", POLICY, e.lineno)
    stmts = policy.get("Statement")
    stmts = [stmts] if isinstance(stmts, dict) else stmts or []
    web = [s for s in stmts if isinstance(s, dict) and s.get("Effect") == "Allow"
           and "sts:AssumeRoleWithWebIdentity" in ([s.get("Action")] if isinstance(s.get("Action"), str) else s.get("Action") or [])]
    if not web:
        fail(f"{POLICY} has no Allow statement for sts:AssumeRoleWithWebIdentity", POLICY)
    for s in web:
        cond = s.get("Condition") or {}
        for op, keys in cond.items():
            if op != "StringEquals" and any(k.startswith(TOKEN) for k in keys or {}):
                fail(f"{op} on a {TOKEN} claim: use StringEquals, so no pattern can widen it", POLICY)
        eq = cond.get("StringEquals") or {}
        values = lambda k: [eq[k]] if isinstance(eq.get(k), str) else eq.get(k) or []
        if values(f"{TOKEN}:aud") != ["sts.amazonaws.com"]:
            fail(f"StringEquals needs {TOKEN}:aud = sts.amazonaws.com", POLICY)
        sub = values(f"{TOKEN}:sub")
        if not sub or not all(isinstance(v, str) and SUBJECT.fullmatch(v) for v in sub):
            fail(f"StringEquals needs {TOKEN}:sub = repo:example-org/example-app:environment:production", POLICY)
PY
