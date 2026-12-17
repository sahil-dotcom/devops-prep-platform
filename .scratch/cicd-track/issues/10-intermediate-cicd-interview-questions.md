# 10: Intermediate CI/CD Interview Questions

**What to build:** The 11 Intermediate Interview Questions are visible in the CI/CD Track, with Key points, Model answers and Follow-ups, and linked to their Labs.

Source: [the CI/CD Track spec](../spec.md), Interview Questions and the links table; research Part 2, I1 to I11.

**Blocked by:** 07, 08

**Status:** done

- [x] One file per question in the Docker Track's format, with ids starting `cicd-` that equal no Lab id
- [x] Key points and Follow-ups taken from research Part 2 (as corrected by the 2026-12-14 spot-checks); Model answers written
- [x] Links: I1 and I4 to `cicd-speed-up-ci`, I7 to `cicd-composite-action`, I9 to `cicd-oidc-deploy`, I10 to `cicd-reusable-secrets`, each with the file chosen; the rest standalone
- [x] I6's source is labelled as a GitHub feature request (community discussion 44490), not an interview page
- [x] All 11 pass the startup structural check and none is hidden

## Comments

- 2026-12-17: I10 links to the callee `publish.yml`, not `release.yml`: the fix it asks about (`environment:` on the job inside the called workflow, declared `secrets:`) lives there.
