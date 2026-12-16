#!/bin/sh
# A seven-commit feature/rate-limit branched from main, then two non-conflicting commits on main.
set -e
# Fixed identity and dates, so every run builds the same hashes; check.sh holds them as constants.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Sam Rivera" GIT_AUTHOR_EMAIL=sam@example.com GIT_COMMITTER_NAME="Sam Rivera" GIT_COMMITTER_EMAIL=sam@example.com
n=0
c() { n=$((n + 1)); export GIT_AUTHOR_DATE="@$((1767225600 + n * 60)) +0000" GIT_COMMITTER_DATE="@$((1767225600 + n * 60)) +0000"; git commit -q "$@"; }
git init -q -b main /lab
cd /lab
mkdir -p src tests
printf 'def handle(request):\n    return {"status": 200}\n' > src/app.py
printf '# gateway\n' > README.md
git add . && c -m "Add gateway skeleton"

git switch -q -c feature/rate-limit
printf 'import time\n\nclass Limiter:\n    pass\n' > src/limiter.py && git add . && c -m "wip"
cat > src/limiter.py <<'PY'
import time


class Limiter:
    """Token bucket: rate tokens a second, up to burst."""

    def __init__(self, rate, burst):
        self.rate, self.burst = rate, burst
        self.tokens, self.last = burst, time.monotonic()

    def allow(self):
        now = time.monotonic()
        self.tokens = min(self.burst, self.tokens + (now - self.last) * self.rate)
        self.last = now
        if self.tokens >= 1:
            self.tokens -= 1
            return True
        return False
PY
c -am "add limiter"
sed -i 's/a second, up to burst/per second, up to burst/' src/limiter.py && c -am "fix typo"
printf 'from src.limiter import Limiter\n\n\ndef test_burst():\n    l = Limiter(1, 2)\n    assert l.allow() and l.allow() and not l.allow()\n' > tests/test_limiter.py && git add . && c -m "add tests"
sed -i 's/self.tokens >= 1/self.tokens >= 1.0/' src/limiter.py && c -am "fixup! add limiter"
printf '\n\ndef test_zero_burst():\n    assert not Limiter(1, 0).allow()\n' >> tests/test_limiter.py && c -am "oops"
sed -i 's/def allow(self):/def allow(self) -> bool:/' src/limiter.py && c -am "address review"

git switch -q main
printf '\nRun: python -m src.app\n' >> README.md && c -am "Document how to run the gateway"
printf 'def handle(request):\n    return {"status": 200, "service": "gateway"}\n' > src/app.py && c -am "Name the service in responses"
# The Learner's own identity, for the commits they make.
git config --file /root/.gitconfig user.name "Alex Learner"
git config --file /root/.gitconfig user.email alex@example.com
