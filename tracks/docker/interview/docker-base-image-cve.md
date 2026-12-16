---
id: docker-base-image-cve
track: docker
level: senior
title: "A CVE lands in your base image tomorrow: how do you patch every service?"
---
A critical CVE is announced tomorrow in a package in your base image, which forty services use. How do you find every affected service and get them all patched, and how would you set things up so the next one is routine?

## Key points
- Know what is running: an image inventory or SBOM per image, so you can query which images contain the package.
- Confirm exposure: is the vulnerable package present, at an affected version, and reachable in each service?
- Use a small set of shared, internally maintained base images, so the fix is made once.
- Rebuild from the patched base and redeploy every service; patching running containers does not stick.
- Automate it: dependency bots or CI that detect a new base digest and open rebuild PRs.
- Pin bases by digest for reproducibility, and let automation move the pins.
- Scan in CI and continuously in the registry, and prefer minimal bases to shrink what can be vulnerable.

## Model answer
The first problem is knowing where the package is. I want an SBOM for every image, generated at build time with Syft, Trivy or BuildKit's `--sbom`, and stored with the image, plus registry scanning such as ECR, Harbor or Docker Scout. Then "which of our running images contain openssl 3.x below the fixed version?" is a query, not an archaeology project. Then I triage: is the package actually in each image at an affected version, and is the vulnerable code reachable? A CVE in a library the service never loads is lower priority than one in its TLS stack, but critical ones get patched everywhere regardless.

The fix itself is a rebuild, not a patch. Containers are immutable, so running `apt-get upgrade` inside them changes nothing that survives a restart. The fix is to update the base image and rebuild every service from it. This is where structure pays off: if the forty services each pick their own base, there are forty fixes. If they all build `FROM` a small set of internal golden base images that the platform team maintains, there is one fix to the base, and then a rebuild of the children. I deploy that through the normal pipeline, with tests and a staged rollout, starting with the most exposed services.

To make the next one routine: pin base images by digest so builds are reproducible, and have Renovate or Dependabot watch the base and open PRs that bump the digest in every repository, with CI building, scanning and testing them, so patching is merging PRs. Rebuild on a schedule even without a CVE, so services never drift far from current. Gate CI on scan results for new critical findings, keep scanning in the registry because new CVEs appear for images already deployed, and use slim or distroless bases so there is less to be vulnerable in the first place.

## Follow-ups
### Why pin the base image by digest rather than a tag such as `python:3.12-slim`?
A tag moves, so two builds of the same commit can differ, and you cannot tell which base a running image used. A digest is immutable; automation updates it deliberately and the change is reviewed and tested.

### There is no fixed version of the package yet. What do you do?
Mitigate: remove the package if it is not needed, switch to a base that does not have it, disable the vulnerable feature or block the attack path in the network or WAF, and track the fix so you rebuild as soon as it ships.

### How do you know the patched image is what is actually running?
Compare the digests in the cluster with the patched ones: running pods report their image digest, and an admission policy can block images that are not signed or that fail the scan.

### What about the scanner's false positives?
Scanners match package versions, not reachability, and distributions backport fixes without changing the upstream version. Record justified exceptions as VEX statements or scanner ignore entries with an expiry date, not by turning the check off.
