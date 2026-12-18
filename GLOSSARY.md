# DevOps Interview Prep

A single-learner, locally hosted training platform that takes a beginner to senior DevOps interview readiness through hands-on practice.

## Curriculum

**Track**:
One technology area of the curriculum (Git, Docker, Terraform, Vault, CI/CD).
_Avoid_: Course, topic, subject

**Level**:
One of three difficulty tiers within a Track: Beginner, Intermediate, Senior.
_Avoid_: Stage, tier, difficulty

**Lab**:
A single hands-on exercise with its own setup, a check that decides pass or fail, and a reset.
_Avoid_: Exercise, challenge, task

**Attempt**:
One go at a Lab by the Learner, from starting it until it is passed or given up. A reset stays within the same Attempt.
_Avoid_: Session, run, try

**Solution**:
The known-good end state of a Lab and how to reach it, revealed when the Learner gives up.
_Avoid_: Answer, fix, reference

**Self-test**:
Running a Lab's setup, check and Solution in a fresh sandbox, and its Teardown for a Terraform Lab, to prove the Lab works on its current content.
_Avoid_: Lab test, verification run

**Hidden Lab**:
A Lab whose Self-test has not passed on its current content. The Learner cannot see it or act on its Attempts until it passes.
_Avoid_: Disabled Lab, draft Lab

**Break-and-fix Lab**:
A Lab whose setup starts in a broken state that the Learner must diagnose and repair.
_Avoid_: Scenario, incident lab, troubleshooting exercise

**Example App**:
The one small web service, with a database where the Track needs one, that every Lab in a Track works on.
_Avoid_: Demo app, sample app, starter project

**Interview Question**:
An architectural trade-off prompt answered in writing and graded, separate from Labs.
_Avoid_: Quiz, question, prompt

**Key point**:
One idea a strong answer to an Interview Question must cover. The Learner ticks the ones they covered.
_Avoid_: Rubric item, criterion

**Model answer**:
The reference answer to an Interview Question, revealed after the Learner has ticked their Key points.
_Avoid_: Solution, correct answer

**Follow-up**:
A deeper "why" probe shown after an Interview Question's Model answer. It is not scored.
_Avoid_: Sub-question, probe

**AttemptId**:
The id that tags an Attempt's AWS resources and names its Terraform state: `<install id>-<Attempt row id>`, unique per progress file and never reused, or `selftest-<random>` for a self-test run.
_Avoid_: Run id, session id

**Teardown**:
Running a Terraform Lab's `teardown.sh` to destroy an Attempt's AWS resources, when the Attempt is Reset, or left or replaced after it is passed or given up.
_Avoid_: Cleanup, destroy

**Startup sweep**:
The deletion at app start of every Track-tagged AWS resource and Terraform state whose AttemptId is not an Active or Starting Attempt in the progress file. Self-test runs are left alone.
_Avoid_: Garbage collection, reaper

**State bucket**:
The S3 bucket `tftrack-state-<account>-<region>` that holds Terraform state for the Labs marked `stateBucket: true`, the three that teach S3 state. The Learner creates and deletes it from the Terraform Track page; every other Lab keeps local state, saved with the Attempt's files.
_Avoid_: Backend bucket, remote state bucket

## Progress

**Review list**:
The Labs and Interview Questions flagged as weak spots: given up and not yet passed, passed only with hints, or scored low. An item stays until a later Attempt or answer clears it.
_Avoid_: Weak spots, revision queue, to-do

## People

**Learner**:
The one person using the platform.
_Avoid_: User, student, candidate
