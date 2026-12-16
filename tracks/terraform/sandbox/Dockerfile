# The Terraform Track's sandbox: docker:dind plus terraform, the AWS CLI and jq. The backend builds it when missing (server/sandbox.ts).
# Built by the classic builder through the Docker API, so no BuildKit-only syntax (heredocs, TARGETARCH).
FROM docker:dind

# A static Go binary, so it runs on Alpine's musl.
COPY --from=hashicorp/terraform:1.17.3 /bin/terraform /usr/local/bin/terraform

# AWS CLI v2 on Alpine: AWS's own installer is built for glibc and does not run on musl,
# so this uses Alpine's community package, which is v2 (`aws --version` prints aws-cli/2.x).
RUN apk add --no-cache aws-cli jq

# The pinned providers as a packed filesystem mirror, so `terraform init` installs them without downloading.
COPY versions.tf /tmp/providers/versions.tf
RUN cd /tmp/providers && terraform providers mirror /usr/local/share/terraform/mirror && rm -rf /tmp/providers
COPY terraformrc /etc/terraformrc
ENV TF_CLI_CONFIG_FILE=/etc/terraformrc
