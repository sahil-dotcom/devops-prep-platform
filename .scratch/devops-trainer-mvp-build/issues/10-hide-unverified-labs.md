# 10: Hide unverified Labs

**What to build:** The Learner never sees a Lab that has not passed self-test for its current content. The startup log says which Labs were hidden and why.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 09 (Self-test CLI)

**Status:** done

- [x] At startup the app validates every `lab.yaml` and recomputes every content hash; it does not run self-test
- [x] A Lab is verified only when `selftest.json` says it passed and its hash matches the current content
- [x] Unverified Labs (failed, never run, stale or with a schema error) are excluded from every API response that lists or counts Labs, and opening one directly is refused
- [x] The startup log names each hidden Lab with its reason
- [x] Attempts on a hidden Lab are kept and reappear once it verifies
- [x] API tests cover: a fixture Lab edited after self-test disappears, then reappears with its Attempts after re-running self-test

## Comments

**2026-12-13, Claude:** Done.
- `unverified(lab)` in `server/content.ts` gives the reason a Lab is hidden: never self-tested, `selftest.json` unreadable, last self-test failed, or content changed since. Schema errors are still reported by `loadLabs`.
- `buildApp` keeps two maps. The API uses only verified Labs, so listing, Next up, opening a Lab and every Attempt route refuse a hidden Lab with 404. The Attempts model keeps every loaded Lab, so leaving a hidden Lab's running sandbox still saves the Learner's files. Attempts stay in the database and come back once the Lab verifies.
- Log line: `Lab hidden: <track>/<id>: <reason>; run npm run selftest <id>`.
- Tests: `testApp` now runs on a temp copy of the fixtures and marks each Lab verified (`markVerified`), so the deliberately broken fixtures stay usable for Attempt tests. `server/verify.test.ts` covers each reason and the edit, hide, self-test, reappear flow.
- Not covered by a test: the log line itself (checked by hand). The Example App is still outside the hash (the shortcut from ticket 09).
