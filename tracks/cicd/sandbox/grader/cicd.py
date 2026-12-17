"""The CI/CD Track's shared grader library, installed as /opt/cicd/cicd.py. Every Lab's check.sh imports it."""
import itertools
import json
import os
import re
import shlex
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
        # The same flags as actionlint() in server/validate.ts, so the editor and the check agree.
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


def lint_criterion(root="."):
    """The `lint` criterion every Lab has: actionlint's first finding over root/.github, with how many more, fails it."""
    @criterion("lint", "actionlint reports no problems")
    def _():
        findings = lint(root=root)
        if findings:
            f = findings[0]
            fail(f["message"] + (f" (and {len(findings) - 1} more)" if len(findings) > 1 else ""), f["filepath"], f["line"])


def load_or_fail(path):
    """load(path), failing the running criterion when the file is missing or not valid YAML (the lint criterion says where)."""
    try:
        return load(path)
    except FileNotFoundError:
        fail(f"{path} does not exist", path)
    except yaml.YAMLError:
        fail(f"{path} is not valid YAML: see lint", path)


def runs_app_tests(script):
    """
    Whether a run: script runs `python -m unittest discover` on app/ (-s app, --start-directory=./app, or app as its first
    argument). A bare `python -m unittest` from the repo root runs 0 tests: app/ has no __init__.py.
    shortcut: a `cd app` or working-directory: app before a bare discover is not recognised; teach it if Learners write that.
    """
    for line in str(script or "").splitlines():
        try:
            words = shlex.split(line, comments=True)
        except ValueError:
            continue
        for i in range(len(words) - 2):
            if words[i:i + 3] != ["-m", "unittest", "discover"]:
                continue
            args, start = iter(words[i + 3:]), None
            for a in args:
                if a in ("-s", "--start-directory"):
                    start = next(args, None)
                elif a.startswith("--start-directory="):
                    start = a.split("=", 1)[1]
                elif a in ("-p", "--pattern", "-t", "--top-level-directory"):
                    next(args, None)
                    continue
                elif a.startswith("-"):
                    continue
                elif a not in ("&&", "||", ";", "|"):
                    start = a
                break
            if start is not None and start.rstrip("/") in ("app", "./app"):
                return True
    return False


_TOKEN = re.compile(r"\s*(?:('(?:[^']|'')*')|(\d+(?:\.\d+)?)|(&&|\|\||==|!=|<=|>=|[<>!(),])|([A-Za-z_][\w.-]*))")
_FUNCTIONS = {"startsWith": lambda a, b: str(a).lower().startswith(str(b).lower()),
              "endsWith": lambda a, b: str(a).lower().endswith(str(b).lower()),
              "contains": lambda a, b: str(b).lower() in str(a).lower()}
_COMPARE = {"==": lambda a, b: a == b, "!=": lambda a, b: a != b, "<": lambda a, b: a < b, "<=": lambda a, b: a <= b,
            ">": lambda a, b: a > b, ">=": lambda a, b: a >= b}


def eval_expr(text, context):
    """
    The value of a GitHub expression (`${{ ... }}` or its inside), with `context` mapping dotted names such as
    github.event_name to values; other names are null. Reads literals, names, ( ), !, == != < <= > >=, && and ||
    (which return an operand, as GitHub's do) and startsWith, endsWith, contains. Strings compare ignoring case.
    Raises ValueError on anything else.
    shortcut: comparisons share one precedence level and do no type coercion; enough for the conditions Labs grade.
    """
    m = re.fullmatch(r"\s*\$\{\{(.*)\}\}\s*", str(text), re.S)
    src, tokens, pos = m.group(1) if m else str(text), [], 0
    while src[pos:].strip():
        t = _TOKEN.match(src, pos)
        if not t:
            raise ValueError(f"cannot read {src[pos:].strip()!r}")
        tokens.append(t.groups())
        pos = t.end()
    i = 0

    def peek(op=None):
        tok = tokens[i] if i < len(tokens) else (None,) * 4
        return tok if op is None else tok[2] == op

    def take(op):
        nonlocal i
        if not peek(op):
            raise ValueError(f"expected {op!r} in {src.strip()!r}")
        i += 1

    def fold(v):
        return v.lower() if isinstance(v, str) else v

    def primary():
        nonlocal i
        string, number, op, name = peek()
        i += 1
        if string is not None:
            return string[1:-1].replace("''", "'")
        if number is not None:
            return float(number) if "." in number else int(number)
        if op == "(":
            v = either()
            take(")")
            return v
        if op == "!":
            return not primary()
        if name in ("true", "false", "null"):
            return {"true": True, "false": False, "null": None}[name]
        if name in _FUNCTIONS and peek("("):
            take("(")
            args = [either()]
            while peek(","):
                take(",")
                args.append(either())
            take(")")
            return _FUNCTIONS[name](*args)
        if name is not None and not peek("("):
            return context.get(name)
        raise ValueError(f"cannot read {src.strip()!r}")

    def compare():
        nonlocal i
        v = primary()
        while peek()[2] in _COMPARE:
            op = peek()[2]
            i += 1
            v = _COMPARE[op](fold(v), fold(primary()))
        return v

    def both():
        v = compare()
        while peek("&&"):
            take("&&")
            r = compare()
            v = v and r
        return v

    def either():
        v = both()
        while peek("||"):
            take("||")
            r = both()
            v = v or r
        return v

    v = either()
    if i < len(tokens):
        raise ValueError(f"cannot read {src.strip()!r}")
    return v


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


def _glob_regex(pattern):
    """
    A GitHub filter pattern as a regex: `*` matches anything but `/`, `**` anything, `**/` also nothing, `?` and `+`
    quantify the preceding character, `[...]` is a character class and `\\` escapes. Not fnmatch: its `*` matches `/`.
    """
    out, i = "", 0
    while i < len(pattern):
        if pattern.startswith("**/", i):
            out, i = out + "(?:.*/)?", i + 3
        elif pattern.startswith("**", i):
            out, i = out + ".*", i + 2
        elif pattern[i] == "*":
            out, i = out + "[^/]*", i + 1
        elif pattern[i] in "?+" and out:
            out, i = out + pattern[i], i + 1
        elif pattern[i] == "[" and "]" in pattern[i:]:
            j = pattern.index("]", i)
            out, i = out + pattern[i:j + 1], j + 1
        elif pattern[i] == "\\" and i + 1 < len(pattern):
            out, i = out + re.escape(pattern[i + 1]), i + 2
        else:
            out, i = out + re.escape(pattern[i]), i + 1
    return out


def glob_match(patterns, path):
    """
    Whether a branch, tag or path filter (one pattern or a list) matches `path`. In a list the last matching pattern
    decides: a `!` pattern excludes and a later positive one re-includes, so only `!` patterns match nothing.
    """
    matched = False
    for p in [patterns] if isinstance(patterns, str) else patterns:
        p = str(p)
        if re.fullmatch(_glob_regex(p[1:] if p.startswith("!") else p), path):
            matched = not p.startswith("!")
    return matched


def expand_matrix(strategy):
    """
    The combinations a job's `strategy` runs, as GitHub expands `strategy.matrix`: the product of its keys, minus every
    combination an `exclude` entry partly matches, then each `include` entry merged into every combination whose original
    keys it does not change (values added by earlier entries may be overwritten), or added on its own if it fits none.
    """
    matrix = dict(strategy["matrix"])
    exclude, include = matrix.pop("exclude", None) or [], matrix.pop("include", None) or []
    keys = list(matrix)
    combos = [dict(zip(keys, values)) for values in itertools.product(*matrix.values())] if keys else []
    combos = [c for c in combos if not any(all(c.get(k) == v for k, v in e.items()) for e in exclude)]
    added = []
    for entry in include:
        fits = [c for c in combos if all(c[k] == v for k, v in entry.items() if k in keys)]
        for c in fits:
            c.update(entry)
        if not fits:
            added.append(dict(entry))
    return combos + added
