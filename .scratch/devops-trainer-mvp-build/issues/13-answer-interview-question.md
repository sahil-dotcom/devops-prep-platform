# 13: Answer an Interview Question

**What to build:** The Learner writes an answer, ticks the Key points they covered, then sees the Model answer and Follow-ups. Their score and history are kept.

Source: [the MVP spec](../../devops-trainer-mvp/spec.md).

**Blocked by:** 11 (Docker Track learning path)

**Status:** done

- [x] The loader reads one markdown file per Interview Question: frontmatter `id`, `track`, `level`, `title`, optional `fromLab` and `file`; body sections: the prompt, Key points, Model answer, Follow-ups (each Follow-up a heading with a short answer). The format is in the rubric ticket
- [x] A structural check at startup hides questions with no Key points, an empty Model answer, an invalid Track or Level, or a `fromLab` that names a missing Lab or file; the startup log names them
- [x] Flow: a plain text answer with no time limit (time spent is recorded); on submit, the Key points appear as a manual checklist; only then are the Model answer and Follow-ups revealed. Follow-ups are unscored and each short answer is revealable
- [x] Score is Key points ticked ÷ total; revealing without answering records 0%
- [x] Each question shows its latest score and answer count; past answers can be viewed; each Level shows "answered X of Y Interview Questions"
- [x] Interview answers are stored as raw rows (answer text, ticks, score, timestamp, time spent)
- [x] API tests cover: the score calculation, reveal-as-0%, a malformed fixture question is hidden, and the counts per Level

## Comments

**2026-12-13, Claude:** Done.
- `server/questions.ts`: `parseQuestion` and `loadQuestions` (files at `tracks/<track>/interview/<id>.md`, in id order within a Level) and the `answers` store. The startup check also hides a question with an empty prompt, a `file` without `fromLab`, an id or track that does not match its path, a `fromLab` Lab in another Track, a Follow-up with no short answer, or a duplicate id. `fromLab` is checked against every loaded Lab, hidden ones included. `file` must exist in that Lab's `solution/` or `files/`, which ticket 14 needs for its fallback. Log line: `Interview Question hidden: <track>/<id>: <reason>`.
- New table `interview_answers` (migration 6): answer, ticks (JSON array of Key point indexes), score, answered_at, seconds.
- API: `GET /api/questions/:id` (the question with its answers, newest first) and `POST /api/questions/:id/answers` `{answer, ticks, seconds}`. A blank answer is a reveal and scores 0. Ticks need a non-blank answer; out-of-range or repeated ticks get 400. `GET /api/tracks/:id` levels now carry `questions` (latest score, answer count) and `answered`.
- The GET returns the whole rubric. The page enforces the order (Key points after Submit, Model answer after ticking). One local Learner can read the files anyway.
- Nothing is stored until the ticks are in: leaving the page between Submit and ticking loses that answer.
- Key points are one per bullet line; a wrapped bullet keeps only its first line (marked `shortcut:` in the parser).
- Web: `/questions/:id` (write, tick, reveal, Answer again, Past answers) and per-Level "Interview Questions: answered X of Y" on the Track page.
- Tests: `server/questions.test.ts`.
