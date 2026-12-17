#!/bin/sh
# One JSON Result per line on stdout, the same five ids on every run. Graded statically: the workflow never runs.
exec python3 -B - <<'PY'
from cicd import criterion, eval_expr, fail, lint_criterion, load_or_fail, uses_refs

WF = ".github/workflows/ci.yml"
# The two events ci.yml runs on, as the github context of each; cancel-in-progress is evaluated in both.
PR = {"github.event_name": "pull_request", "github.ref": "refs/pull/7/merge", "github.ref_name": "7/merge",
      "github.head_ref": "feature", "github.base_ref": "main", "github.event.pull_request": {"number": 7}}
MAIN = {"github.event_name": "push", "github.ref": "refs/heads/main", "github.ref_name": "main", "github.head_ref": ""}


lint_criterion()


def doc():
    d = load_or_fail(WF)
    if not isinstance(d, dict) or not isinstance(d.get("jobs"), dict):
        fail(f"{WF} has no jobs", WF)
    return d


def concurrency():
    """The workflow's concurrency, or failing that every job's, as (where, map with group and cancel-in-progress)."""
    d = doc()
    blocks = [("the workflow", d["concurrency"])] if "concurrency" in d else \
        [(f"job {n}", j.get("concurrency")) for n, j in d["jobs"].items() if isinstance(j, dict)]
    if not blocks or any(c is None for _, c in blocks):
        fail("the workflow has no concurrency: block, so every push starts a run that nothing cancels", WF)
    return [(w, {"group": c} if isinstance(c, str) else c) for w, c in blocks]


@criterion("concurrency-group", "Runs are grouped per workflow and ref, with a fallback")
def _():
    for where, c in concurrency():
        g = str(c.get("group", ""))
        if "github.workflow" not in g:
            fail(f"the concurrency group of {where} does not include github.workflow, so other workflows share it", WF)
        if "github.ref" not in g and "github.head_ref" not in g:
            fail(f"the concurrency group of {where} does not include the ref, so every branch shares one group", WF)
        if "||" not in g:
            fail(f"the concurrency group of {where} has no fallback: github.head_ref is empty on pushes, add || github.ref", WF)


@criterion("cancel-only-prs", "Superseded runs are cancelled on pull requests only")
def _():
    for where, c in concurrency():
        cancel = c.get("cancel-in-progress")
        if cancel is True:
            fail(f"cancel-in-progress: true on {where} also cancels runs on main; make it an expression", WF)
        if not (isinstance(cancel, str) and "${{" in cancel):
            fail(f"{where} never cancels a superseded run: set cancel-in-progress to an expression", WF)
        try:
            on_pr, on_main = (eval_expr(cancel, ctx) for ctx in (PR, MAIN))
        except (ValueError, TypeError) as e:
            fail(f"cannot read cancel-in-progress on {where} ({e}): test github.event_name == 'pull_request'", WF)
        if not on_pr:
            fail(f"cancel-in-progress on {where} is false on pull requests, so superseded PR runs go on: test github.event_name == 'pull_request'", WF)
        if on_main:
            fail(f"cancel-in-progress on {where} is true on a push to main, so it cancels runs every merge needs", WF)


def caches():
    """(setup-python steps with cache: pip, actions/cache steps)."""
    refs = uses_refs(doc())
    pip = [r for r in refs if str(r["uses"]).startswith("actions/setup-python@") and r["with"].get("cache") == "pip"]
    return pip, [r for r in refs if str(r["uses"]).startswith("actions/cache@")]


@criterion("cache-key", "pip downloads are cached, keyed on requirements.txt and the OS")
def _():
    pip, cache = caches()
    if pip:
        return
    if not cache:
        fail("nothing caches pip: add actions/cache, or cache: pip on actions/setup-python", WF)
    for r in cache:
        key = str(r["with"].get("key", ""))
        if not ("hashFiles(" in key and "requirements.txt" in key and "runner.os" in key):
            fail(f"the actions/cache key {key!r} must include runner.os and hashFiles of requirements.txt", WF)


@criterion("restore-keys", "A cache miss falls back to the newest older cache")
def _():
    pip, cache = caches()
    if pip and not cache:
        return  # setup-python has its own fallback rules
    if not cache:
        fail("nothing caches pip yet", WF)
    for r in cache:
        key = str(r["with"].get("key", ""))
        prefixes = [k.strip() for k in str(r["with"].get("restore-keys", "")).splitlines() if k.strip()]
        if not any(key.startswith(p) and "hashFiles(" not in p for p in prefixes):
            fail("actions/cache has no restore-keys line that is the key up to the hash, such as pip-${{ runner.os }}-", WF)
PY
