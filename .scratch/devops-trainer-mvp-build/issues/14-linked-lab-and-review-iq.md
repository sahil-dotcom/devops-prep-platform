# 14: Linked Lab files and Interview Questions on the Review list

**What to build:** The Learner sees their own Lab file beside a linked Interview Question, and low-scoring questions join the Review list.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 12 (Review list for Labs), 13 (Answer an Interview Question)

**Status:** done

- [x] With `fromLab` and `file`, the question shows that file from the Learner's latest passed Attempt of the Lab
- [x] If the Lab is not passed yet, it shows the Solution's version of the file with a note saying so; `fromLab` without `file` shows no file
- [x] An Interview Question is on the Review list when its latest answer is under 60%, and it clears when a later answer reaches 60% or more
- [x] API tests cover: own file versus Solution fallback, joining the list under 60%, and clearing at 60% or more

## Comments

**2026-12-13, Claude:** Done.
- `attempts.linkedFile(lab, path)`: the file from the latest copy of the Lab's latest Passed Attempt (Check always saves one first), else `solution/<file>`, else `files/<file>`, with `mine: false`. The file comes from a pass even when the Lab is hidden now: it is still the Learner's work.
- `GET /api/questions/:id` carries `labFile: {lab: {id, title}, path, content, mine}` only when the question has both `fromLab` and `file`.
- Review list on `GET /api/tracks/:id`: the Lab entries, then questions whose latest answer is under 0.6, by Level then id, as `{id, title, reason: 'low-score', score}`. A reveal (0%) counts as low.
- Web: the question page shows the file under the prompt (a note when it is the Solution's); the Review list links `low-score` entries to `/questions/:id`.
- Tests: `server/questions.test.ts`, the last two tests. The 60% boundary uses a five-Key-point question written into a copy of the fixtures.
