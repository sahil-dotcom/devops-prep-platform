# 14: Terraform Track acceptance run

**What to build:** The Terraform Track meets its "done when" on the real app and the real account.

Source: [the Terraform Track spec](../spec.md), "Track done when".

**Blocked by:** 08, 09, 13

**Status:** ready-for-human (the Learner plays the Labs and checks the bill)

- [ ] `npm run selftest` over the Terraform Track: all 12 Labs verified, including step 7
- [ ] After that run, `aws resourcegroupstaggingapi get-resources --tag-filters Key=Track,Values=terraform` returns nothing
- [ ] All 31 Interview Questions visible
- [ ] The Learner passes the Beginner Level and answers one Interview Question at each Level on the real app
- [ ] At month end, the sandbox account's bill is under USD 1 and the budget action never fired
