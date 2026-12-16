# 08: Leave a Lab and come back

**What to build:** The Learner can open another Lab mid-Attempt and later return to find their work restored, with only one sandbox using memory at a time.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 04 (Edit Lab files in the browser)

**Status:** done

- [x] Opening another Lab destroys the current sandbox; that Attempt stays Active
- [x] A copy of the editor files is saved in SQLite on leaving
- [x] Returning to an Active Attempt rebuilds the sandbox in this order: starting files, then the Example App when opted in (once the Example App ticket exists), then setup, then the Learner's saved files
- [x] An Active Attempt continues on the current content after a Lab is edited
- [x] API tests cover: switching Labs leaves exactly one sandbox, and returning restores a file edited before leaving

## Comments

### 2026-12-13: built and tested; done

- **Leaving is noticed on the server**, so no browser event is needed. Opening any Lab (and Start a new Attempt) first calls `leaveOthers`. For every other sandbox of this instance, it saves a copy of the editor files when the Attempt is Active and running, then destroys the sandbox. Only one sandbox runs.
  - Starting Attempts are not copied: their `/lab` holds only starting files.
  - Passed and Gave up ones are not copied either: the Gave up diff uses the copy taken at Give up.
  - If the copy fails, the error goes back to the request and nothing is destroyed.
- **Shutdown and startup**: `onClose` saves copies the same way, then cleans up. So does `onReady`, which saves the work from sandboxes a crashed app left behind. A failure there is logged, so the app still starts and stops.
- **Return**: an Active Attempt with no running sandbox goes to Starting and is rebuilt. The order is starting files, setup, then the latest file copy taken since the Attempt's last Reset (new `reset_at`, migration 5). The Example App step comes in ticket 15.
  - Only paths that are still `editorFiles` are written, and setup and starting files are read from disk at build time. So the Attempt continues on the Lab's current content.
  - A failed setup on return leaves the Attempt in Starting, and Retry setup restores the files too.
  - Reset never restores, because every copy it could use is older than `reset_at`.
- **`sandboxes.list()`** lists the instance's Attempt sandboxes, running or not.
- **SQLite note**: a trailing `--` comment in an `alter table add column` is stored in the table definition and breaks the table ("incomplete input"). Migration comments go in JavaScript.
- **Tests** (19, about 319 s):
  - Leaving: switching to another Lab leaves exactly one sandbox, the Attempt left behind stays Active, and the copy saved on leaving holds the edit.
  - Return: after editing that Lab's `setup.sh` in a copy of the content, returning resumes the same Attempt with the edited file and the new setup's output. Reset afterwards gives the starting files.
  - Restart: an edit survives `app.close()` and a new app on the same DB.
- **Seen in Chrome** (Playwright, real key presses): typed into the editor, went to another Lab 150 ms later (before the 1 s autosave), and came back. The edit was in `/lab` and in the editor, there were no console errors, and only one sandbox ran at a time. Stopping the server saved a copy and removed the sandbox.
- **Known limits**:
  - The keepalive save sent as the page closes races with the next page's open. It won once in testing, but nothing orders the two.
  - If Docker itself stops (a WSL shutdown) while the app is closing, the sandbox may already be gone. Edits since the last Check or leave are then lost.
  - Files changed only in the terminal are saved, because the copy reads `/lab`. Files outside `editorFiles` are not saved.
