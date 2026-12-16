#!/bin/sh
# One JSON Result per line on stdout, the same five ids on every run. Graded statically: the workflow never runs.
exec python3 -B - <<'PY'
import re
import sys
sys.path.insert(0, "/opt/cicd")
import yaml
from cicd import criterion, expand_matrix, fail, lint, load

WF = ".github/workflows/ci.yml"
EXPECTED = sorted([("ubuntu-latest", "3.11"), ("ubuntu-latest", "3.12"), ("ubuntu-latest", "3.13"),
                   ("windows-latest", "3.13"), ("ubuntu-latest", "3.14")])
MATRIX_REF = re.compile(r"\$\{\{\s*matrix\.([\w-]+)\s*\}\}")


@criterion("lint", "actionlint reports no problems")
def _():
    findings = lint(root=".")
    if findings:
        f = findings[0]
        fail(f["message"] + (f" (and {len(findings) - 1} more)" if len(findings) > 1 else ""), f["filepath"], f["line"])


def job():
    """The test job: the one that sets up Python."""
    try:
        d = load(WF)
    except yaml.YAMLError:
        fail(f"{WF} is not valid YAML: see lint", WF)
    jobs = d.get("jobs") if isinstance(d, dict) else None
    for j in (jobs or {}).values():
        if isinstance(j, dict) and any(str(s.get("uses", "")).startswith("actions/setup-python@")
                                       for s in j.get("steps") or [] if isinstance(s, dict)):
            return j
    fail("no job has an actions/setup-python step", WF)


def python_version():
    j = job()
    step = next(s for s in j["steps"] if isinstance(s, dict) and str(s.get("uses", "")).startswith("actions/setup-python@"))
    return (step.get("with") or {}).get("python-version")


def combos():
    strategy = job().get("strategy")
    if not isinstance(strategy, dict) or not isinstance(strategy.get("matrix"), dict):
        fail("the test job has no strategy.matrix", WF)
    return expand_matrix(strategy)


def render(value, combo):
    """`value` with every ${{ matrix.key }} replaced by the combination's value, as GitHub fills it in."""
    return MATRIX_REF.sub(lambda m: str(combo.get(m[1], "")), str(value))


def label(combo):
    return f"{render(job().get('runs-on'), combo)} {render(python_version(), combo)}"


@criterion("combinations", "The matrix runs the 5 expected combinations")
def _():
    got = sorted((render(job().get("runs-on"), c), render(python_version(), c)) for c in combos())
    if got != EXPECTED:
        fail("the matrix runs " + (", ".join(f"{o} {p}" for o, p in got) or "nothing") +
             "; expected " + ", ".join(f"{o} {p}" for o, p in EXPECTED), WF)


@criterion("no-fail-fast", "One failing combination does not cancel the others")
def _():
    if (job().get("strategy") or {}).get("fail-fast") is not False:
        fail("strategy.fail-fast is not false, so the first failing job cancels the rest (the default is true)", WF)


EXPR = re.compile(r"\$\{\{\s*matrix\.([\w-]+)\s*(?:(==|!=)\s*(true|false|null|-?[\d.]+|'[^']*'))?\s*\}\}")


def continues(value, combo):
    """
    Whether continue-on-error is true for `combo`.
    shortcut: evaluates only a literal, ${{ matrix.k }} and ${{ matrix.k ==/!= literal }}; extend if Learners need more.
    """
    if isinstance(value, bool) or value is None:
        return bool(value)
    m = EXPR.fullmatch(str(value).strip())
    if not m:
        fail(f"continue-on-error: {value} is not a form this check evaluates: use ${{{{ matrix.experimental == true }}}}", WF)
    key, op, lit = m.groups()
    v = combo.get(key)
    if not op:
        return bool(v) and v != "false"
    lit = lit[1:-1] if lit[0] == "'" else yaml.safe_load(lit)
    equal = str(v) == str(lit) if isinstance(v, str) or isinstance(lit, str) else v == lit  # '3.14' == 3.14, as GitHub coerces
    return equal == (op == "==")


@criterion("experimental-allowed", "Only the experimental combination may fail without failing the run")
def _():
    value = job().get("continue-on-error")
    for c in combos():
        experimental = render(python_version(), c) == "3.14"
        if continues(value, c) != experimental:
            fail(f"continue-on-error is {'false' if experimental else 'true'} for {label(c)}" +
                 (": its failure fails the run" if experimental else ": its failures would be hidden"), WF)


@criterion("uses-matrix", "The setup step takes python-version from the matrix")
def _():
    if not MATRIX_REF.search(str(python_version())):
        fail(f"actions/setup-python has python-version: {python_version()}; use ${{{{ matrix.<key> }}}}", WF)
PY
