# Pin every action by commit SHA

`/lab` is the Example App's repo (`app/`) with two workflows, `.github/workflows/ci.yml` and `.github/workflows/release.yml`, and a local composite action, `.github/actions/setup-app/action.yml`, that both use.

A third-party action your team relies on was compromised, and its tags were moved to malicious code: every workflow that used it by tag ran the attacker's code with its token. Security now requires every action to be pinned to a full commit SHA, with the tag in a comment. `action-shas.txt` lists the approved SHA for each action (the sandbox cannot reach GitHub to look them up).

Local actions (`./...`) and Docker images (`docker://...`) stay as they are. And keep every `with:` input valid: once an action is pinned by SHA, actionlint no longer checks its inputs.

Nothing here runs on GitHub: the check reads your files and never fetches an action. It passes when:

- actionlint reports no problems
- every remote `uses:`, in the workflows and in the composite action, is pinned to a 40-character commit SHA
- each SHA is the one `action-shas.txt` lists for that action
- every `with:` input of those actions exists

Run `cat action-shas.txt` and `actionlint` in the terminal, then press **Check**.
