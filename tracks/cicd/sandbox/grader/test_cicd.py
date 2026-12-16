"""Unit tests of the grader library. The image build runs them, so a broken helper fails the build."""
import contextlib
import io
import json
import os
import tempfile
import unittest

from cicd import criterion, fail, lint, load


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


if __name__ == "__main__":
    unittest.main()
