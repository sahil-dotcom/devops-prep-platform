#!/bin/sh
# One JSON Result per line on stdout, the same four ids on every run. Graded statically: no workflow runs and nothing is fetched.
exec python3 -B - <<'PY'
import glob
import re
import sys
sys.path.insert(0, "/opt/cicd")
from cicd import criterion, fail, lint, load, uses_refs

FILES = sorted(glob.glob(".github/workflows/*.y*ml")) + sorted(glob.glob(".github/actions/*/action.y*ml"))
PINNED = re.compile(r"^[^./][^@]*@[0-9a-f]{40}$")

# The inputs actionlint 1.7.12 knows for these actions (by major tag); it stops checking them once they are SHA-pinned.
INPUTS = {
    "actions/checkout": "clean fetch-depth fetch-tags filter github-server-url lfs path persist-credentials ref repository "
                        "set-safe-directory show-progress sparse-checkout sparse-checkout-cone-mode ssh-key ssh-known-hosts "
                        "ssh-strict ssh-user submodules token",
    "actions/setup-python": "allow-prereleases architecture cache cache-dependency-path check-latest freethreaded python-version "
                            "python-version-file token update-environment",
    "actions/upload-artifact": "compression-level if-no-files-found include-hidden-files name overwrite path retention-days",
    "softprops/action-gh-release": "append_body body body_path discussion_category_name draft fail_on_unmatched_files files "
                                   "generate_release_notes make_latest name overwrite_files prerelease preserve_order "
                                   "previous_tag repository tag_name target_commitish token working_directory",
}


@criterion("lint", "actionlint reports no problems")
def _():
    findings = lint(root=".")
    if findings:
        f = findings[0]
        fail(f["message"] + (f" (and {len(findings) - 1} more)" if len(findings) > 1 else ""), f["filepath"], f["line"])


def remote():
    """Every remote uses: as (file, where, ref): local ./ actions and docker:// images are exempt."""
    for path in FILES:
        doc = load(path)
        for r in uses_refs(doc if isinstance(doc, dict) else {}):
            u = str(r["uses"])
            if u.startswith("./") or u.startswith("docker://"):
                continue
            where = (f"job {r['job']} " if r["job"] else "") + (f"step {r['step']}" if r["step"] else "")
            yield path, where.strip(), r


@criterion("all-pinned", "Every remote action is pinned to a full commit SHA")
def _():
    for path, where, r in remote():
        if not PINNED.match(str(r["uses"])):
            fail(f"{where}: {r['uses']} is not pinned to a 40-character commit SHA", path)


@criterion("approved-shas", "Every pinned SHA is the one action-shas.txt approves for that action")
def _():
    approved = set()
    with open("action-shas.txt") as f:
        for line in f:
            if line.strip() and not line.startswith("#"):
                action_tag, sha = line.split()
                approved.add((action_tag.split("@")[0], sha))
    for path, where, r in remote():
        if PINNED.match(str(r["uses"])) and tuple(r["uses"].split("@")) not in approved:
            fail(f"{where}: {r['uses']} is not a SHA that action-shas.txt lists for {r['uses'].split('@')[0]}", path)


@criterion("inputs-still-valid", "Every with: input exists on its action")
def _():
    for path, where, r in remote():
        known = INPUTS.get(str(r["uses"]).split("@")[0])
        bad = sorted(k for k in r["with"] if known and k not in known.split())
        if bad:
            fail(f"{where}: {r['uses'].split('@')[0]} has no input {', '.join(bad)}", path)
PY
