The logs repeat `Worker (pid:…) was sent SIGKILL! Perhaps out of memory?`, and `docker inspect` shows `OOMKilled: true`. The kernel's OOM killer fires when the container's memory cgroup reaches its limit, and it kills the process using the most memory: a worker, not PID 1. The gunicorn master survives, boots a replacement, and that one is killed too. So the container never exits and `RestartCount` stays 0: the failure shows only in the logs and as dropped requests. If PID 1 were the biggest process, as in a single-process app, you would see the other face of the same problem: exit code 137 (128 + SIGKILL) and a restart loop.

`WEB_CONCURRENCY: "5"` is the classic `2 x cores + 1`, a CPU rule. In a container the memory limit is the real budget. `docker stats` with one worker shows about 55 MB, and each further worker adds about 40 MB. Two workers fit in 128 MB with headroom, and three do not:

```yaml
      # Sized to the memory limit, not the cores: about 40 MB per worker.
      WEB_CONCURRENCY: "2"
```

Raising `mem_limit` is just as valid when you need the concurrency, as long as the reason is written down so the next person does not "optimise" it back. Keep `memswap_limit` equal to the limit: with swap the container slows to a crawl instead of failing visibly. For more concurrency per MB, `--threads` (gthread workers) share one copy of the cache.
