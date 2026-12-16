---
id: docker-tags-vs-digests
track: docker
level: beginner
title: "Staging and production both run `myapp:latest` but behave differently. How do you prove what each runs?"
---
Staging and production both run `myapp:latest`, but they behave differently. How do you prove which image each one is actually running, and how do you stop this from happening again?

## Key points
- With no tag, Docker uses `:latest`, which is only a tag name; it does not mean "the newest".
- A tag is mutable: it can be pushed again to point at a different image at any time.
- A digest (`myapp@sha256:...`) is a hash of the content, so it names exactly one image and clients verify the bytes against it.
- `docker image inspect --format '{{.RepoDigests}}'` shows the digest a host pulled, which you can compare across environments.
- A multi-platform tag points to an index of per-platform manifests, each with its own digest; `docker buildx imagetools inspect` lists them.
- Deploy immutable tags (such as the git SHA) or digests, and move them on purpose, because a pinned digest gets no security fixes by itself.

## Model answer
`latest` is just the default tag name. It is not a version and not necessarily the newest build. More importantly, any tag can be moved: whoever pushes `myapp:latest` next changes what it means. Each host keeps whatever it pulled last, so staging may have pulled on Monday and production on Thursday, and both say `latest`.

To prove what is running, I compare digests, not tags. On each host, `docker inspect --format '{{.Image}}' <container>` gives the local image ID, and `docker image inspect --format '{{.RepoDigests}}' <image id>` gives the registry digest it was pulled as. If staging and production show different `sha256:` digests, they run different images, and the registry can tell me which build each digest came from. A digest is a hash of the image's manifest content, so the same digest means the same bytes; the client verifies that when it pulls. For multi-platform images I also check which platform each host pulled, because one tag can point at different per-platform manifests, which `docker buildx imagetools inspect myapp:latest` lists.

To prevent it, I stop deploying mutable tags. CI tags every image with something unique, such as the git commit SHA, and deployments reference that tag or, better, the digest itself, `myapp@sha256:...`. Where the registry supports it, such as ECR, I turn on tag immutability so a tag cannot be overwritten. The trade-off is that a pinned image never changes, including for security fixes, so I need a process, such as Renovate or a rebuild pipeline, that moves the pin deliberately and through testing.

## Follow-ups
### A Kubernetes Deployment uses a mutable tag with `imagePullPolicy: IfNotPresent`. What happens when someone re-pushes that tag?
Nodes that already have the tag keep using the old image, and new nodes pull the new one, so Pods in one Deployment run different code. Nothing restarts, because the Pod spec did not change.

### Is the image ID the same as the digest?
No. The image ID is the hash of the image's config, and the repo digest is the hash of the manifest in the registry. Compare like with like.

## Sources
- Asked in: https://kodekloud.com/blog/docker-interview-questions/ ; https://www.dataquest.io/blog/docker-interview-questions-and-answers
- https://docs.docker.com/reference/cli/docker/image/pull/
- https://github.com/opencontainers/image-spec/blob/main/descriptor.md
- https://github.com/opencontainers/image-spec/blob/main/image-index.md
- https://docs.docker.com/reference/cli/docker/buildx/imagetools/inspect/
- https://kubernetes.io/docs/concepts/containers/images/
