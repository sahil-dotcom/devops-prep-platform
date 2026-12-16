`permissions:` at the top of the workflow is the default for every job that has none of its own. Listing any scope sets every scope you did not list to `none`, so `permissions: {contents: read}` means "read the code, nothing else" for `test`, which needs no block of its own.

A job's own `permissions:` replaces the workflow block, it is not added to it. `comment` gets `pull-requests: write` alone: it never checks out code, it only calls the API with `GH_REPO`. `release` gets `contents: write`, which covers checking out and uploading release assets; it needs nothing else.

Set the workflow block even when every job has its own: a job added later then starts from read-only, instead of the repository's default token permissions, which an organization or an older repository may set to read and write for every scope. `permissions: {}` at the top works too, as long as `test` then gets `contents: read` itself.
