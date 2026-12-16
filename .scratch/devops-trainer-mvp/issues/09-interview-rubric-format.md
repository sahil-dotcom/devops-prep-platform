# Grilling: Interview Question rubric format and feedback

Type: grilling
Status: resolved

## Question

What does an Interview Question file look like (prompt, rubric key points, model answer, follow-up "why" probes), and how does feedback work: how key points are detected or ticked, when the model answer is revealed, and how self-scores feed progress, including what self-score counts as "low" for the Review list (see the learning path ticket)? Also: should Interview Mode be able to review the Learner's own Lab configs (for example "explain why your Dockerfile is ordered this way")?

## Answer

Settled with the Learner on 2026-12-12. **Key point**, **Model answer** and **Follow-up** were added to `GLOSSARY.md`. No ADR was written, because all of this is cheap to reverse.

**File**: one markdown file per Interview Question at `tracks/docker/interview/<id>.md`.
```markdown
---
id: docker-layer-order
track: docker
level: intermediate
title: Why order matters in your Dockerfile
fromLab: docker-shrink-image   # optional: show the Learner's own file
file: Dockerfile               # optional, with fromLab
---
Walk me through why your Dockerfile is ordered this way.

## Key points
- Each instruction is a cached layer; a change invalidates every later layer.
- ...

## Model answer
...

## Follow-ups
### What changes if you COPY the whole context before installing dependencies?
<short model answer>
```

**Flow**
1. The Learner writes an answer in a plain text box. There is no time limit; time spent is recorded.
2. On submit, the Key points appear as a checklist beside the answer, and the Learner ticks the ones they covered. Ticks are manual only, with no keyword matching.
3. Only then is the Model answer revealed, followed by the Follow-ups. Each Follow-up is optional, unscored, and has a revealable short model answer.
4. Revealing without answering is allowed and records 0%.

**Score**: Key points ticked ÷ total, unweighted. There is no separate rating.

**Own Lab work**: with `fromLab` and `file`, the Learner's file from their latest passed Attempt of that Lab is shown beside the prompt. If they haven't passed it yet, the Lab's solution is shown instead, with a note saying so. The rubric stays fixed.

**Progress and the Review list**
- An Interview Question is low when its **latest** answer covered under 60% of its Key points, and it leaves the Review list when a later answer reaches 60% or more. This refines the learning path ticket.
- Each Interview Question shows its latest score and its answer count. Each Level shows "answered X of Y Interview Questions". Past answers are kept and viewable, but not charted.
