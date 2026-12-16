# Grilling: learning path and progress model

Type: grilling
Status: resolved

## Question

How does the Learner move through Tracks and Levels: strictly linear unlocks, free choice, or a recommended path with skips allowed? What does progress record (passed Labs, attempts, time, hints used, Interview Question self-scores), and is there a review loop for weak spots?

## Answer

Settled with the Learner on 2026-12-12. **Review list** was added to `GLOSSARY.md`. No ADR was written, because all of this is cheap to reverse.

- **Path**: everything is open. Each Track lists its Levels in order and marks one **Next up** item, the first Lab not yet passed in Level order. Nothing is locked.
- **Level complete**: every Lab in the Level has been passed at least once. Interview Questions show their own progress but don't count towards completing a Level.
- **Stored (SQLite), raw facts only**:
  - Attempt: Lab, state, start and end times, active time, reset count, hints revealed, saved files.
  - Interview answer: Interview Question, answer text, self-score, timestamp.
  - Derived, never stored: passed or not, number of Attempts, best time, passed without hints.
- **Passed stays passed**: a later Attempt that ends in Gave up does not undo an earlier pass. A given-up Lab stays not passed until an Attempt passes.
- **Review list**: Labs given up and not passed since, Labs passed only with hints, and Interview Questions self-scored low. An item clears when a later Attempt passes without hints, or a later answer scores higher. The "low" threshold is set by the Interview Question rubric ticket.
- **Reset all progress**: delete the SQLite file, as the README documents. No button in the MVP.
- **Out of scope**: spaced repetition.

## Comments

### 2026-12-12: refined by the Interview Question rubric ticket

"Low" means under 60% of Key points on the **latest** answer. An Interview Question leaves the Review list when a later answer reaches 60% or more, not merely when it scores higher.
