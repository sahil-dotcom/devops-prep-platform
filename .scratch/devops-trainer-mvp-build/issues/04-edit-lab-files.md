# 04: Edit Lab files in the browser

**What to build:** The Learner edits the Lab's files in Monaco tabs. Edits reach the sandbox about a second after typing stops, so commands in the terminal see what is on screen. This completes the IDE layout from the Lab view prototype.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 03 (Check a Lab and pass it)

**Status:** done

- [x] `monaco-editor` pinned to 0.54.x and loaded locally (the React wrapper's loader is configured with the bundled Monaco, not a CDN)
- [x] Tabs appear only for `editorFiles`; contents are read from the sandbox's `/lab`
- [x] Autosave writes to `/lab` about 1 s after typing stops, by tar over exec
- [x] Files changed from the terminal show in the editor when the Learner refocuses the tab or presses Check
- [x] A copy of the editor files is saved in SQLite at each Check
- [x] The layout: instructions and hints on the left, the editor above the terminal in the centre, results on the right, actions in the header
- [x] API tests cover: an autosaved file is visible to a command in the sandbox, and a copy is stored at Check

## Comments

### 2026-12-13: done

- **Monaco**: `monaco-editor` `^0.54.0` (0.54.x only) and `@monaco-editor/react` 4.7, both dev dependencies like React. `loader.config({ monaco })` hands the wrapper the bundled Monaco; the editor worker is a Vite `?worker`. In a browser, every request went to the app and none to a CDN. The loader's default jsdelivr URL is still in the bundle as dead code. The bundle is 4.2 MB, because it includes every Monaco language; trimming it is optional for a local app.
- **API**: `GET /api/attempts/:id/files` returns `{path: content}` for the `editorFiles` read from `/lab` (a missing file is left out). `PUT /api/attempts/:id/files` with `{path, content}` returns 204. Only paths in `editorFiles` are accepted (400 otherwise), because the path is used in a shell command in the sandbox. Both share the 404/409 sandbox lookup with Check (`withSandbox` in `app.ts`).
- **Deviation**: autosave writes with `cat` over exec (the existing `putFile`), not tar. The reason for the spec's choice still holds, since neither uses `docker cp`, which fails under Sysbox. `cat` also keeps the file's mode, which tar would overwrite.
- **Copies at Check**: migration 2 adds `file_copies (attempt_id, taken_at, files JSON)`. The copy is read from `/lab` just before `check.sh` runs, so it is what was checked, including any terminal edits. The leave-and-return ticket can reuse this table for copies saved on leaving.
- **Web**: `web/Editor.tsx` has one Monaco model per file, writes happen in order, and saving shows Saving…/Saved/Not saved. Check saves pending edits first (if a save failed, the check does not run) and reloads the files afterwards. Reloading also happens on window focus and on editor focus. A reload only replaces a file with no unsaved local edits, so nothing typed during a long check is lost. On `pagehide`, pending edits are sent with `keepalive`.
- **Layout**: variant A as a CSS grid (`web/styles.css`). Hints are not in the left column yet; revealing them belongs to ticket 07.
- **Seen in a browser** (Obscura, port 3301, fixture Labs). Monaco loaded `hello.txt` from the sandbox. A typed edit reached `/lab` about 1 s later and showed Saved. A change made with `docker exec` showed up on window focus. An edit typed just before Check was sent (PUT) before the check, and the SQLite copy held it. Obscura's `type` does not drive Monaco, so the edits were made with input events. Its WebSocket still delivers no frames, so the terminal was not exercised there; the API test covers the terminal path.
- The suite is 11 tests and takes about 120 s.
