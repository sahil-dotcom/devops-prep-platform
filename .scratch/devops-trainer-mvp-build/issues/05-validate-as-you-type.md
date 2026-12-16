# 05: Check files as you type

**What to build:** The Learner sees Dockerfile and Compose problems flagged in the editor, with line and column, as they type. The same list in the results column also holds check results.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 04 (Edit Lab files in the browser)

**Status:** done

- [x] `POST /api/validate {path, content}` returns results in the shared result shape and never touches the sandbox
- [x] hadolint is baked into the `app` image as a binary called directly (no `docker run` per validation)
- [x] Compose files are validated against a vendored Compose JSON schema with ajv; JSON-pointer errors are mapped to lines with `yaml`'s line counter
- [x] `monaco-yaml` 5.5.1 gives schema autocomplete for compose files
- [x] The editor debounces about 400 ms; results appear as Monaco markers and in the shared results list next to check criteria
- [x] Verified in a real browser that `monaco-yaml` works with Monaco 0.54.x (only the build had been verified)
- [x] API tests cover: a Dockerfile with a known hadolint warning, a compose file with a schema error at a known line, and a clean file

## Comments

### 2026-12-13: built; one item left for a human

Everything is built and tested except the real-browser check of `monaco-yaml` autocomplete. It is `ready-for-human` for that one item; tick it and mark the ticket done after.

- **API**: `POST /api/validate {path, content}` (`server/validate.ts`) chooses the linter by file name and returns `Result[]`; other files get `[]`. It runs no sandbox.
  - **Dockerfiles** (`Dockerfile`, `Dockerfile.*`, `*.dockerfile`): hadolint v2.16.1 with `--no-fail -f json -` and the file on stdin, about 40 ms. Each finding becomes `{id: code, title: "DL3007 (warning)", message, line, column}`.
  - **Compose files** (`compose.y(a)ml`, `docker-compose.y(a)ml`, `compose.*.y(a)ml`): YAML syntax errors come first. Otherwise the file is checked against the vendored schema with ajv. A JSON pointer is mapped to a node with `doc.getIn`, then to a line with `LineCounter`. An unknown key points at the key itself; a path that does not exist falls back to its nearest parent.
- **Schema**: `server/schemas/compose-spec.json`, taken from compose-spec/compose-spec `main` on 2026-12-13. It is draft 2020-12, so it needs `Ajv2020`, and it reports unknown keys as `unevaluatedProperties`. The web editor imports the same file.
- **Shared result shape**: gains an optional `column` (also accepted from `check.sh`), because the ticket asks for line and column.
- **Image**: the Dockerfile copies `/bin/hadolint` (a static binary) from `hadolint/hadolint:v2.16.1-alpine`. The image was built and `hadolint --version` checked inside it. Host tests need hadolint on `PATH` (the README explains how), or `HADOLINT=/path`.
- **Web**: lint runs 400 ms after typing stops, and once per file on load. A slower, older answer is dropped. Findings appear as warning markers, with the whole line underlined, and in one results list: lint first (⚠️), in `editorFiles` order, then the check criteria. `monaco-yaml` 5.5.1 is set up with the schema inline, `enableSchemaRequest: false` and `validate: false`, so the server is the only source of findings and markers aren't duplicated.
- **Tests**: one API test covers a DL3007 Dockerfile, a compose file with errors at known lines and columns, a YAML syntax error, clean files, a non-lint file, and a 400 for a bad body. The suite is 12 tests, about 116 s.
- **Seen in Obscura** (a throwaway Lab with a Dockerfile and a compose.yaml): both findings showed in the list with file:line:column and a squiggle. An edit re-linted (DL3007 became DL3061). The yaml worker loaded, there were no console errors, and nothing fetched the schema from the network.
- **Not verified (needs a real browser)**: `monaco-yaml` autocomplete in compose.yaml. Obscura's synthetic key events do not drive Monaco, Claude in Chrome was not connected, and Windows Chrome's debug port is not reachable from WSL under NAT. To check it: start the app, open a Lab with a `compose.yaml` editor file, and inside a service on a new line type `res` then Ctrl+Space; `restart` should be offered. One risk: the schema is draft 2020-12, and yaml-language-server may support draft 2020-12 only in part; `properties` completion is the part that matters.

### 2026-12-13: verified in a real browser; done

- **Chrome 159**, headless in WSL, driven by the Playwright MCP with real key presses. It used the same throwaway Lab (a Dockerfile and a compose.yaml).
  - **Autocomplete works with Monaco 0.54.0.** Inside `services.web`, on a new line, `res` and then Ctrl+Space offered `mem_reservation`, `pull_refresh_after` and `device_cgroup_rules`. `heal` and Ctrl+Space offered `healthcheck`. Keys the service already has (`restart`) are left out, which is correct. Suggestions open on Ctrl+Space only, not while typing (Monaco's default `quickSuggestions` for YAML).
  - The draft 2020-12 schema did not get in the way: suggestions come from `properties`.
  - DL3007 and the Compose finding showed in the results list. The editor autosaved (Saved). There were no console errors or warnings, and nothing was fetched from off-site.
- **The terminal also works in Chrome**, which Obscura could not show (ticket 04): `echo term-$((40+2))` came back as `term-42` over the WebSocket.
- **Fixed**: YAML syntax messages ended with "at line N, column M:", which repeated the position the list already shows. That text is now removed.
- **Note for browser tests**: in Chrome, Monaco 0.54 takes input through `div.native-edit-context` (the EditContext API). Its `textarea` is a read-only stub, so focusing it and sending text does nothing. Click on a line, then send key presses.
