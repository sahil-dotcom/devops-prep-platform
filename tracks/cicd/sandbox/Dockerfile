# The CI/CD Track's sandbox: docker:dind plus actionlint, python3 with PyYAML, and git. The backend builds it when missing (server/sandbox.ts).
# Built by the classic builder through the Docker API, so no BuildKit-only syntax (heredocs, TARGETARCH).
FROM docker:dind

# A static Go binary, so it runs on Alpine's musl.
COPY --from=rhysd/actionlint:1.7.12 /usr/local/bin/actionlint /usr/local/bin/actionlint

# docker:dind has no Python. Verified 2026-12-16 on Alpine 3.25.0: all three install cleanly from the main/community repos
# (python3 3.14.11, py3-yaml 6.0.4, git 2.56.1).
RUN apk add --no-cache python3 py3-yaml git

# The shared grader library every Lab's check.sh imports, on the path of every python3. Its unit tests run here, so a broken
# helper fails the build.
COPY grader/ /opt/cicd/
ENV PYTHONPATH=/opt/cicd
RUN PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s /opt/cicd
