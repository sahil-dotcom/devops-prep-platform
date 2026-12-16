Docker reuses a step from the cache only while that step and every step before it are unchanged. For a `COPY`, unchanged means the files it copies have the same content. `COPY app/ .` copies `app.py`, so editing `app.py` breaks the cache at that step, and every step after it runs again, `pip install` included.

Copy what the install needs first (`requirements.txt` and the wheels), run `pip install`, and only then copy `app.py`. Now an edit to `app.py` invalidates only the last `COPY`. Order steps from the least to the most often changed.

`.dockerignore` keeps files out of the build context: they are never sent to the builder, so they cannot end up in a layer or break a `COPY`'s cache. Its patterns match from the context root, so `__pycache__` alone misses `app/__pycache__`. `**/__pycache__` matches at any depth. Leaving out `.git` keeps the context small and keeps the repo's history out of any `COPY . .`.
