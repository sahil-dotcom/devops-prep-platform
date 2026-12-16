---
id: docker-provenance-signing
track: docker
level: senior
title: "Prove the production image was built by your CI from a specific commit and not changed since."
---
An auditor asks you to prove that the image running in production was built by your CI from a specific commit and has not been changed since. How do you do it, and how do you make it enforceable?

## Key points
- Deploy by digest: a digest is a hash of the content, so the same digest proves the same bytes.
- BuildKit attestations record how an image was built (provenance) and what it contains (SBOM), in in-toto format.
- Provenance at `mode=min` is added by default; `--provenance=mode=max` records more detail, such as build arguments and source.
- Attestations are stored as manifests attached to the image index, readable with `docker buildx imagetools inspect <image> --format "{{json .Provenance}}"`.
- Provenance is not a signature: sign the digest with Sigstore Cosign or Notation, because Docker Content Trust and Notary v1 are retired.
- Enforce it at deploy time with an admission policy that only admits signed images from your registry.

## Model answer
There are three separate claims to prove: which bytes are running, how they were built, and that the build record can be trusted.

Which bytes: production must run an image by digest, `app@sha256:...`. A digest is a hash of the image content, and the runtime verifies the bytes it pulls against it, so if production runs that digest, nothing has changed. I can show it from the running Pods' `imageID` or `docker inspect` on the host.

How it was built: BuildKit can attach attestations to an image. Provenance, in the SLSA format as an in-toto statement, records the builder, the build's inputs and, with `--provenance=mode=max`, details such as the source repository, the commit and build arguments. An SBOM attestation, `--sbom=true`, lists the packages inside. They are stored as extra manifests attached to the image index, so they travel with the image and can be read from the registry without pulling it: `docker buildx imagetools inspect app@sha256:... --format "{{json .Provenance}}"`. With the default `docker` driver this needs the containerd image store.

Why trust it: provenance is a claim, not proof, because anyone who can push could push a fake one. So CI signs the digest. With Sigstore Cosign keyless signing, the signature is tied to the CI job's OIDC identity, for example a specific workflow in a specific repository, and is logged in a public transparency log. Docker Content Trust and Notary v1 are retired, so Cosign or Notation is the current route. `cosign verify` with the expected identity and issuer then proves the digest was signed by our pipeline.

Making it enforceable: an admission controller, such as Kyverno or the Sigstore policy controller, rejects any Pod whose image is not referenced by digest, from our registry, with a valid signature and provenance from our CI identity. Then "prove it" becomes a property of the cluster, not an investigation.

## Follow-ups
### How would you enforce at deploy time that only signed images from your registry can run?
An admission policy in Kubernetes, with Kyverno `verifyImages` or the Sigstore policy controller, that checks the signature and signer identity for every image, resolves tags to digests, and rejects anything else. Start in audit mode to find unsigned images first.

### What does a reproducible build add on top of provenance?
Provenance says what the build used; reproducibility means anyone can rebuild from the same inputs and get the same digest, so the claim can be checked independently. It needs pinned inputs and fixed timestamps, such as `SOURCE_DATE_EPOCH`.

## Sources
- Asked in: https://www.secondtalent.com/interview-guide/docker/ ; https://www.adaface.com/pl/blog/docker-interview-questions
- https://github.com/opencontainers/image-spec/blob/main/descriptor.md
- https://docs.docker.com/reference/cli/docker/image/pull/
- https://docs.docker.com/build/metadata/attestations/
- https://docs.docker.com/reference/cli/docker/buildx/imagetools/inspect/
- https://docs.docker.com/retired/
- Note: the research found Docker's retired-features page giving 2026-12-08 for the Docker Content Trust shutdown, while other Docker pages give later dates, so no date is stated here.
