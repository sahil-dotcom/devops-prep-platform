"""Unit tests of the grader library. The image build runs them, so a broken helper fails the build."""
import contextlib
import io
import json
import os
import tempfile
import unittest

from cicd import (SCOPES, criterion, eval_expr, expand_matrix, fail, glob_match, job_permissions, lint, lint_criterion, load,
                  load_or_fail, runs_app_tests, uses_refs)


TMP = tempfile.TemporaryDirectory()  # removed at exit, so the image build leaves no test folders behind


def tree(files):
    """A temporary folder holding `files` ({repo path: text}). It has no .git of its own."""
    root = tempfile.mkdtemp(dir=TMP.name)
    for path, text in files.items():
        os.makedirs(os.path.dirname(os.path.join(root, path)), exist_ok=True)
        with open(os.path.join(root, path), "w") as f:
            f.write(text)
    return root


class Load(unittest.TestCase):
    def test_on_is_the_key_on_not_true(self):
        root = tree({"ci.yml": "on:\n  push:\n    branches: [main]\njobs: {}\n"})
        doc = load(os.path.join(root, "ci.yml"))
        self.assertEqual(doc["on"], {"push": {"branches": ["main"]}})
        self.assertNotIn(True, doc)


def wf(text):
    return load(os.path.join(tree({"w.yml": text}), "w.yml"))


def only(**granted):
    """Every scope none except `granted` (scope names with _ for -)."""
    return {s: granted.get(s.replace("-", "_"), "none") for s in SCOPES}


JOBS = "jobs:\n  a: {runs-on: x}\n  b:\n    runs-on: x\n    permissions: {pull-requests: write}\n"


class JobPermissions(unittest.TestCase):
    def test_a_workflow_block_applies_to_a_job_without_one_and_unlisted_scopes_are_none(self):
        self.assertEqual(job_permissions(wf("on: push\npermissions: {contents: read}\n" + JOBS), "a"), only(contents="read"))

    def test_a_job_block_replaces_the_workflow_block(self):
        self.assertEqual(job_permissions(wf("on: push\npermissions: {contents: read}\n" + JOBS), "b"), only(pull_requests="write"))

    def test_read_all_write_all_and_empty_expand(self):
        for block, value in (("read-all", "read"), ("write-all", "write"), ("{}", "none")):
            perms = job_permissions(wf(f"on: push\npermissions: {block}\n" + JOBS), "a")
            self.assertEqual(perms, dict.fromkeys(SCOPES, value), block)

    def test_no_block_anywhere_is_none_meaning_the_repository_default(self):
        self.assertIsNone(job_permissions(wf("on: push\n" + JOBS), "a"))

    def test_an_unknown_shorthand_is_an_error(self):
        with self.assertRaises(ValueError):
            job_permissions(wf("on: push\npermissions: read\n" + JOBS), "a")


class UsesRefs(unittest.TestCase):
    def test_every_step_and_job_uses_with_its_location(self):
        doc = wf("""on: push
jobs:
  call:
    uses: ./.github/workflows/x.yml
  test:
    steps:
      - run: echo
      - uses: actions/cache@v4
        with: {key: k}
""")
        self.assertEqual(uses_refs(doc), [
            {"uses": "./.github/workflows/x.yml", "job": "call", "step": None, "with": {}},
            {"uses": "actions/cache@v4", "job": "test", "step": 2, "with": {"key": "k"}},
        ])

    def test_composite_action_steps_have_no_job(self):
        doc = wf("name: a\nruns:\n  using: composite\n  steps:\n    - uses: actions/setup-python@v5\n")
        self.assertEqual(uses_refs(doc), [{"uses": "actions/setup-python@v5", "job": None, "step": 1, "with": {}}])


CALLEE = """on:
  workflow_call:
    inputs:
      python-version: {type: string, required: true}
jobs:
  test: {runs-on: ubuntu-latest, timeout-minutes: 5, steps: [{run: echo hi}]}
"""


class Lint(unittest.TestCase):
    def test_a_missing_required_input_of_a_local_callee_is_found_without_a_git_folder(self):
        root = tree({
            ".github/workflows/python-ci.yml": CALLEE,
            ".github/workflows/ci.yml": "on: push\njobs:\n  ci:\n    uses: ./.github/workflows/python-ci.yml\n",
        })
        [f] = lint(root=root)
        self.assertEqual((f["filepath"], f["line"]), (".github/workflows/ci.yml", 4))
        self.assertIn('"python-version" is required', f["message"])

    def test_messages_name_repo_paths_not_the_temporary_folder(self):
        root = tree({".github/workflows/ci.yml": "on: push\njobs:\n  ci:\n    uses: ./.github/workflows/gone.yml\n"})
        [f] = lint([".github/workflows/ci.yml"], root=root)
        self.assertIn("open .github/workflows/gone.yml:", f["message"])
        self.assertNotIn(tempfile.gettempdir(), f["message"])

    def test_a_clean_workflow_has_no_findings(self):
        self.assertEqual(lint(root=tree({".github/workflows/python-ci.yml": CALLEE})), [])


def printed(check):
    """The Result lines one `criterion` prints, as dicts."""
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        criterion("c", "A criterion")(check)
    return [json.loads(line) for line in out.getvalue().splitlines()]


class LoadOrFail(unittest.TestCase):
    def test_a_missing_file_or_broken_yaml_fails_the_criterion_naming_the_file(self):
        root = tree({"bad.yml": "on: [push\n"})
        for path, message in (("gone.yml", "does not exist"), ("bad.yml", "is not valid YAML: see lint")):
            [r] = printed(lambda: load_or_fail(os.path.join(root, path)))
            self.assertEqual((r["pass"], r["message"], r["file"]), (False, f"{os.path.join(root, path)} {message}", os.path.join(root, path)))

    def test_a_good_file_loads(self):
        self.assertEqual(load_or_fail(os.path.join(tree({"w.yml": "on: push\n"}), "w.yml")), {"on": "push"})


class LintCriterion(unittest.TestCase):
    def lines(self, root):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            lint_criterion(root)
        return [json.loads(line) for line in out.getvalue().splitlines()]

    def test_the_first_finding_fails_it_with_the_count_of_the_rest(self):
        bad = "on: push\njobs:\n  a:\n    uses: ./.github/workflows/gone.yml\n  b:\n    uses: ./.github/workflows/gone2.yml\n"
        [r] = self.lines(tree({".github/workflows/ci.yml": bad}))
        self.assertEqual((r["id"], r["title"], r["pass"], r["file"], r["line"]), ("lint", "actionlint reports no problems", False, ".github/workflows/ci.yml", 4))
        self.assertTrue(r["message"].endswith(" (and 1 more)"), r["message"])

    def test_a_clean_tree_passes(self):
        self.assertEqual(self.lines(tree({".github/workflows/python-ci.yml": CALLEE})), [{"id": "lint", "title": "actionlint reports no problems", "pass": True}])


class RunsAppTests(unittest.TestCase):
    def test_discovery_of_app_passes(self):
        for run in ("python -m unittest discover -s app", "python3 -m unittest discover -s ./app -v", "python -m unittest discover --start-directory=app/",
                    "pip install -r app/requirements.txt\npython -m unittest discover -v -p 'test_*.py' -s 'app'", "python -m unittest discover app"):
            self.assertTrue(runs_app_tests(run), run)

    def test_a_bare_unittest_or_another_folder_fails(self):
        # From the repo root a bare `python -m unittest` runs 0 tests: app/ has no __init__.py.
        for run in ("python -m unittest", "python -m unittest discover", "python -m unittest discover -s tests", "echo -m unittest discover -s apps", None):
            self.assertFalse(runs_app_tests(run), run)


PR = {"github.event_name": "pull_request", "github.ref": "refs/pull/7/merge", "github.ref_name": "7/merge", "github.head_ref": "feature"}


class EvalExpr(unittest.TestCase):
    def test_comparisons_logic_and_precedence(self):
        for text, value in (("${{ github.event_name == 'pull_request' }}", True), ("${{ 'PULL_REQUEST' == github.event_name }}", True),
                            ("${{ github.ref != 'refs/heads/main' }}", True), ("${{ !(github.event_name == 'push') }}", True),
                            ("${{ github.event_name == 'push' || github.ref_name == '7/merge' }}", True),
                            ("${{ github.event_name == 'pull_request' && github.ref == 'refs/heads/main' }}", False),
                            ("${{ !github.head_ref }}", False), ("${{ github.head_ref || github.ref }}", "feature"),
                            ("${{ startsWith(github.ref, 'refs/pull/') }}", True), ("${{ contains(github.ref, 'heads') }}", False),
                            ("${{ github.base_ref }}", None), ("${{ 'it''s' == 'IT''S' }}", True), ("${{ true && 1 }}", 1)):
            self.assertEqual(eval_expr(text, PR), value, text)

    def test_what_it_cannot_read_is_an_error(self):
        for text in ("${{ github.ref == }}", "${{ fromJSON('x') }}", "${{ github.ref ~ 'x' }}", "${{ (true }}"):
            with self.assertRaises(ValueError, msg=text):
                eval_expr(text, PR)


class Criterion(unittest.TestCase):
    def test_a_check_that_returns_passes(self):
        self.assertEqual(printed(lambda: None), [{"id": "c", "title": "A criterion", "pass": True}])

    def test_fail_gives_the_message_file_and_line(self):
        def check():
            fail("no timeout", ".github/workflows/ci.yml", 3)
        self.assertEqual(printed(check), [{"id": "c", "title": "A criterion", "pass": False,
                                           "message": "no timeout", "file": ".github/workflows/ci.yml", "line": 3}])

    def test_any_exception_is_a_failing_result_with_the_same_id(self):
        self.assertEqual(printed(lambda: {}["jobs"]), [{"id": "c", "title": "A criterion", "pass": False, "message": "KeyError: 'jobs'"}])


class GlobMatch(unittest.TestCase):
    def test_a_single_star_stops_at_a_slash(self):
        self.assertTrue(glob_match("app/*", "app/x.py"))
        self.assertFalse(glob_match("app/*", "app/sub/x.py"))

    def test_a_double_star_crosses_slashes(self):
        self.assertTrue(glob_match("app/**", "app/sub/x.py"))
        self.assertTrue(glob_match("**/README.md", "README.md"))
        self.assertTrue(glob_match("**.js", "src/js/app.js"))
        self.assertFalse(glob_match("app/**", "docs/readme.md"))

    def test_other_characters_are_literal(self):
        self.assertTrue(glob_match(".github/workflows/ci.yml", ".github/workflows/ci.yml"))
        self.assertFalse(glob_match(".github/workflows/ci.yml", ".github/workflows/ciXyml"))

    def test_a_list_applies_its_patterns_in_order(self):
        self.assertFalse(glob_match(["docs/**", "!docs/*.md"], "docs/readme.md"))
        self.assertTrue(glob_match(["docs/**", "!docs/*.md", "docs/readme.md"], "docs/readme.md"))
        self.assertTrue(glob_match(["docs/**", "!docs/*.md"], "docs/sub/readme.md"))
        self.assertFalse(glob_match(["!docs/**"], "app/x.py"))


class ExpandMatrix(unittest.TestCase):
    def test_exclude_removes_every_combination_it_partly_matches(self):
        strategy = {"matrix": {"os": ["linux", "windows"], "py": ["3.11", "3.12"], "arch": ["x64", "arm"],
                               "exclude": [{"os": "windows", "py": "3.11"}]}}
        self.assertEqual(len(expand_matrix(strategy)), 6)
        self.assertNotIn({"os": "windows", "py": "3.11", "arch": "arm"}, expand_matrix(strategy))

    def test_include_extends_matching_combinations_or_adds_its_own(self):
        # The worked example in GitHub's "Expanding or adding matrix configurations".
        strategy = {"matrix": {"fruit": ["apple", "pear"], "animal": ["cat", "dog"], "include": [
            {"color": "green"},
            {"color": "pink", "animal": "cat"},
            {"fruit": "apple", "shape": "circle"},
            {"fruit": "banana"},
            {"fruit": "banana", "animal": "cat"},
        ]}}
        self.assertEqual(expand_matrix(strategy), [
            {"fruit": "apple", "animal": "cat", "color": "pink", "shape": "circle"},
            {"fruit": "apple", "animal": "dog", "color": "green", "shape": "circle"},
            {"fruit": "pear", "animal": "cat", "color": "pink"},
            {"fruit": "pear", "animal": "dog", "color": "green"},
            {"fruit": "banana"},
            {"fruit": "banana", "animal": "cat"},
        ])

    def test_a_matrix_of_only_include_runs_each_entry(self):
        self.assertEqual(expand_matrix({"matrix": {"include": [{"a": 1}, {"b": 2}]}}), [{"a": 1}, {"b": 2}])


if __name__ == "__main__":
    unittest.main()
