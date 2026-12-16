# Prototype: Lab view layout

Type: prototype
Status: resolved
Blocked by: 06

## Question

How should the Lab view lay out its parts for one Attempt: the `lab.md` instructions, the Monaco editor over `editorFiles`, the xterm.js terminal, check and linter results (the shared result shape), hints, and the Reset, Check and Give up actions? Show the Starting state (including a setup failure with Retry), Active, Passed and Gave up (solution side by side). Try several radically different layouts on one route and pick one. Inputs: the Lab lifecycle ticket.

## Comments

### 2026-12-12: three variants built

Prototype (throwaway): [prototype-lab-view/index.html](../prototype-lab-view/index.html). Serve it with `python3 -m http.server 4000 -d .scratch/devops-trainer-mvp/prototype-lab-view` and open http://localhost:4000. Switch with `?variant=A|B|C&state=starting|setup-failed|active|check-failed|passed|gave-up`, the bottom bar, or the arrow keys. It uses a real xterm.js terminal with canned output and a textarea standing in for Monaco.

- **A, IDE**: instructions and hints on the left; the editor above the terminal in the centre; results (linter warnings plus check criteria) on the right; actions in the header.
- **B, Terminal-first**: the terminal fills the stage; instructions and editor sit in a collapsible drawer above it; a right rail holds the status, checklist, hints and actions.
- **C, Guided page**: one scrolling page of numbered steps (read, edit, try in the terminal, check), plus Stuck? hints, with a sticky action bar.

Gave up shows the Learner's Dockerfile beside the solution with the differences marked. Give up asks for confirmation in a dialog.

Waiting on: the Learner's pick, or a mix of parts from several variants.

## Answer

**Variant A, the IDE layout.** The Learner picked it on 2026-12-12.

- **Header**: Track › Level › Lab breadcrumb and title; Attempt meta (Attempt number, resets, hints used, time); the actions for the current state.
  - Active: Reset, Give up, Check.
  - Starting: a spinner.
  - Setup failed: Retry setup.
  - Passed: Reset and a Next up link.
  - Gave up: Start a new Attempt.
- **Left column**: `lab.md` instructions, the status banner for the current state, and hints revealed one at a time.
- **Centre**: the Monaco editor (tabs over `editorFiles`) above the xterm.js terminal.
- **Right column**: results. Linter warnings and check criteria share one list, in the shared result shape, followed by a collapsible check log (stderr). When setup fails, the column shows the setup log instead.
- **Gave up**: the editor area becomes the Learner's file beside the solution, with the differences marked. Give up asks for confirmation in a modal dialog first.
- **Rendering**: native `<details>` for the logs and a `<dialog>` for the confirmation.

Prototype (throwaway, primary source): [prototype-lab-view/index.html](../prototype-lab-view/index.html), variant A.
