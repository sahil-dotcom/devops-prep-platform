---
id: docker-overlay2
track: docker
level: senior
title: "Postgres on overlay2 is slow on writes, and another app fails with `EXDEV` on a rename. Explain both."
---
A Postgres container writes its data to its root filesystem on overlay2, with no volume, and is slow on writes. Separately, an app in another container fails with `EXDEV` when it renames a directory that came from the image. Explain both, and fix them.

## Key points
- overlay2 stacks the image's read-only `lowerdir` layers under a writable `upperdir`, and `merged` is the container's view.
- The first write to a file from the image copies the whole file up into the writable layer, even for a one-byte change.
- Write-heavy data belongs in a volume, which bypasses the storage driver and its copy-on-write.
- Renaming a directory works only if it is entirely in the upper layer; otherwise `rename(2)` returns `EXDEV`.
- Apps should handle `EXDEV` by copying and deleting, as `mv` does; or the data should live in a volume.
- On XFS, overlay2 needs `d_type` support (`ftype=1`, checked with `xfs_info`).

## Model answer
Both come from how overlay2 builds a container's filesystem. The image's layers are read-only directories, the `lowerdir`s, stacked under one writable directory per container, the `upperdir`. The kernel's overlay filesystem merges them into the view the container sees. Reading is cheap: a file is read from whichever layer has it. Writing is where it costs.

For Postgres, the problem is copy-on-write. The first time a file from a lower layer is modified, overlay copies the whole file up into the writable layer before the write goes through. That is a big delay for large files, and database files are large. Every write also goes through the overlay layer rather than straight to the underlying filesystem. And the data is in the writable layer, so it is lost when the container is removed. The fix is a volume: `-v pgdata:/var/lib/postgresql/data`. A volume is a plain directory on the host filesystem, bypassing the storage driver entirely, so Postgres gets native write performance and its data survives the container. The official Postgres image declares that path as a `VOLUME` for this reason, so someone must have overridden it or used a custom image.

For the rename, overlay has a documented limitation. `rename(2)` of a directory only works if both the source and target are in the upper layer. A directory that came from the image lives in a lower layer, and overlay does not support moving it, so the call returns `EXDEV`, the "cross-device link" error. Well-written code, like the `mv` command, handles `EXDEV` by copying and deleting instead. If the app cannot be changed, the directory it manipulates should be on a volume, which is a normal filesystem.

I would also check the host side: on XFS, overlay2 needs `ftype=1`, which `xfs_info` shows, and without it Docker will not use overlay2 properly.

## Follow-ups
### How would you measure how much of a container's write traffic goes to the writable layer versus volumes?
`docker ps --size` and `docker diff` show what the writable layer holds. For I/O rates, compare `io.stat` per device in the container's cgroup, or use `iostat` on the devices behind `/var/lib/docker` and the volume paths.

### The host runs out of inodes while `df -h` shows free space. What do you check?
`df -i` for inode usage on the filesystem behind `/var/lib/docker`, then which images, layers or containers hold many small files. Removing unused images and build cache frees the inodes.

## Sources
- Asked in: https://adhdecode.com/interviews/docker/union-filesystems-and-overlay2/ ; https://www.adaface.com/pl/blog/docker-interview-questions
- https://docs.docker.com/engine/storage/drivers/overlayfs-driver/
- https://docs.docker.com/engine/storage/drivers/
- https://docs.docker.com/engine/deprecated/
- Unverified: `df -i` as the check for inode exhaustion was not traced to a primary source.
