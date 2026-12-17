# 13: CI/CD Track acceptance run

**What to build:** The CI/CD Track meets its "done when" on the real app.

Source: [the CI/CD Track spec](../spec.md), "Track done when".

**Blocked by:** 05, 09, 10, 11

**Status:** ready-for-human (the Learner plays the Labs offline)

- [x] Self-test over the CI/CD Track: all 12 Labs verified
- [x] All 30 Interview Questions visible
- [ ] With the app and sandbox images built, the network off: a CI/CD Attempt starts, actionlint markers appear while typing, and Check works
- [ ] The Learner passes the Beginner Level and answers one Interview Question at each Level on the real app

## Comments

- 2026-12-17: the two automatable boxes are checked on `cicd-track` at 567dddb, after the code review fixes. `node server/selftest.ts <id>` passed for each of the 12 CI/CD Labs, with no warnings, and `selftest.json` is committed for each. `server/questions.test.ts` asserts 30 CI/CD questions (8/11/11) with no structural warnings and the 14 Lab links. Full `npm test`: 46 of 47 pass. The one failure, "a setup that runs past setupTimeoutSeconds is a setup failure", is a timing assertion (< 25 s) that predates this Track. It took 39.7 s with the host loaded and passed on its own in 24.7 s. The two offline boxes are for the Learner.
