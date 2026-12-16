"""Unit tests of the grader library. The image build runs them, so a broken helper fails the build."""
import contextlib
import io
import json
import os
import tempfile
import unittest

from cicd import criterion, expand_matrix, fail, glob_match, lint, load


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
