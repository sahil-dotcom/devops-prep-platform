# DevOps Interview Prep

A single-Learner platform that runs locally and takes you from beginner to senior DevOps interview readiness through hands-on Labs and Interview Questions. The MVP covers the Docker Track.

It runs under WSL2 with Docker Compose. Each Lab gets a throwaway sandbox with its own Docker engine (Sysbox), so nothing you do in a Lab touches your machine.

## Host setup (once)

These steps take a clean WSL2 Ubuntu 24.04 to a running platform.

### 1. WSL: systemd, memory, CPUs, NAT networking

In WSL, make `/etc/wsl.conf` contain:

```ini
[boot]
systemd=true
```

In Windows, make `%UserProfile%\.wslconfig` contain:

```ini
[wsl2]
memory=8GB
processors=4
```

Do **not** set `networkingMode=mirrored`: it breaks Sysbox. Leave networking on the default NAT mode.

Then run `wsl --shutdown` from Windows and reopen WSL. Check with `ps -p 1 -o comm=` (it should print `systemd`), `nproc` (`4`) and `free -g`.

### 2. Docker Engine in WSL

Install Docker Engine from Docker's apt repository: <https://docs.docker.com/engine/install/ubuntu/>. Docker Desktop and the snap package won't work, because Sysbox can't be added to them. Add yourself to the `docker` group (`sudo usermod -aG docker $USER`, then reopen the shell) and check that `docker compose version` works and `command -v docker` prints `/usr/bin/docker`. If Docker Desktop is installed on Windows, its `docker` is on the WSL `PATH` too and passes the first check before Docker Engine is even installed.

### 3. Sysbox CE 0.7.2

The package install guide is <https://github.com/nestybox/sysbox/blob/master/docs/user-guide/install-package.md>.

- **Remove all containers first** (`docker rm -f $(docker ps -aq)`). The installer edits `/etc/docker/daemon.json` and restarts Docker.
- Download and install the amd64 package:

  ```sh
  curl -fLO https://github.com/nestybox/sysbox/releases/download/v0.7.2/sysbox-ce_0.7.2.linux_amd64.deb
  sudo apt-get install ./sysbox-ce_0.7.2.linux_amd64.deb
  ```

- Check that `docker info` lists `sysbox-runc` under Runtimes and that `systemctl is-active sysbox` prints `active`.

Sysbox is not officially supported on WSL2, but it is known to work with the settings above.

## Run

Put this project folder in your WSL home directory, on the Linux filesystem rather than under `/mnt/c`, and run everything from inside it:

```sh
cd ~/Interview_prep
docker compose up -d --build
```

Open <http://127.0.0.1:3300>. The platform listens on localhost only, on purpose: the `app` service holds the Docker socket (see `docs/adr/0002-backend-holds-docker-socket.md`). If port 3300 is taken, start it with `APP_PORT=3400 docker compose up -d`.

Two services run:

- `app`: the web app and API. It creates and removes Lab sandboxes.
- `hubmirror`: a Docker Hub pull-through cache on the `labnet` network. Images Labs pull are cached in the `hubcache` volume, so after first use Labs work without internet.

Stop with `docker compose down`. Your progress and the image cache are kept.

## Terraform Track setup (once, needs internet)

The Terraform Track runs against a real AWS account that you own (see `docs/adr/0003-terraform-track-on-real-aws.md`). Every Lab stays within AWS's always-free limits. You never paste access keys: the app signs in with your IAM Identity Center profile and uses a Lab role whose permissions are limited.

1. **Create a separate AWS account for this, on the Paid plan.** Do not use your work or personal account. Do not use the Free plan either: Free-plan accounts are suspended after 6 months and their data erased unless upgraded. Paid-plan accounts still get the free credits.
2. **Sign in with IAM Identity Center.** Enable IAM Identity Center and give yourself a permission set on the sandbox account (for example `AdministratorAccess`). Then, on this machine:

   ```sh
   aws configure sso --profile tftrack-admin
   aws sso login --profile tftrack-admin
   ```

3. **Apply the bootstrap.** It creates the Lab role (limited to resources named `tftrack-*` in one region), account-wide S3 Block Public Access, and a USD 5 monthly budget. At 100% of actual spend the budget denies the Lab role everything. Read `tracks/terraform/bootstrap/main.tf` first if you like; it is short.

   ```sh
   cd tracks/terraform/bootstrap
   cat > terraform.tfvars <<'EOF'
   sso_permission_set = "AdministratorAccess"   # the permission set from step 2
   budget_email       = "you@example.com"
   EOF
   AWS_PROFILE=tftrack-admin terraform init
   AWS_PROFILE=tftrack-admin terraform apply
   ```

   Keep `terraform.tfstate` in that folder (it is not committed): you need it to change or remove the bootstrap later. To remove it, delete the state bucket on the Terraform Track page if it exists, then run `terraform destroy`.
4. **Fill in `.env`** at the project root:

   ```sh
   cd ../../..
   cp .env.example .env              # first time only
   ```

   Set `AWS_PROFILE=tftrack-admin` in `.env`. Then replace the three `TFTRACK_` lines with the values from `terraform -chdir=tracks/terraform/bootstrap output -raw env`.
5. **Optional, if the account is in an AWS Organization:** attach `tracks/terraform/bootstrap/optional-scp.json` to it as a service control policy. It denies every region except `us-east-1` (edit it if you chose another), and denies EC2 instances, NAT gateways, RDS, new KMS keys and new Secrets Manager secrets. This applies to every user in the account, including you.

6. **Restart the app** (`docker compose up -d`). It reads `.env` and mounts your `~/.aws` read-only, except `~/.aws/sso/cache`, which it mounts writable so it can save a refreshed sign-in token. It never writes anything else there. If you started the app before you had a `~/.aws` folder, Docker created it owned by root: run `sudo chown -R "$USER" ~/.aws` once.

**The state bucket.** Labs keep their Terraform state with your files on this machine, so nothing stands in AWS between Labs. Only the three Labs that teach S3 state (`tf-remote-backend`, `tf-stale-lock` and `tf-secret-leak`) need an S3 bucket, `tftrack-state-<account>-<region>`. Before you open one of them, press **Create state bucket** on the Terraform Track page. When you are done with them, press **Delete state bucket**: it deletes every state file version, then the bucket. The app refuses while one of those Labs has an Attempt in progress. The bucket costs only while it exists.

When your sign-in expires, the app says so when you open a Terraform Lab or press Check. Run `aws sso login --profile tftrack-admin` again.

At every start, the app deletes the Lab resources, and the state in the state bucket if it exists, in the sandbox account of every Attempt that is not in progress in its progress file, and lists them in its log. Each Attempt's resources are tagged with its id, so this catches anything a crash or a deleted progress file left behind. Self-test's own resources (`selftest-` ids) are left alone. So use the sandbox account with one copy of the app only: a second copy would delete the first one's resources. If your sign-in has expired at startup, the log says the sweep failed. It runs again at the next start.

## Progress

Progress is one SQLite file, `data/progress.db`. Docker creates `data/` as root, so resetting needs sudo:

```sh
docker compose stop app && sudo rm data/progress.db && docker compose start app
```

## Development

Requires Node 24, which runs the TypeScript server directly with no build step.

The tests and the dev server also need hadolint 2.16.1 and actionlint 1.7.12 on `PATH` (the app image has both built in). Copy them from their images:

```sh
c=$(docker create hadolint/hadolint:v2.16.1-alpine) && docker cp $c:/bin/hadolint ~/.local/bin/hadolint && docker rm $c
c=$(docker create rhysd/actionlint:1.7.12) && docker cp $c:/usr/local/bin/actionlint ~/.local/bin/actionlint && docker rm $c
```

```sh
npm install
npm test             # API tests (in-process Fastify, a fresh SQLite file per test)
npm run typecheck
npm run dev:server   # API on 127.0.0.1:3300
npm run dev:web      # Vite dev server, proxies /api to the API
npm run selftest [lab-id]   # self-test every Lab, or one, and write its selftest.json
```

Self-test runs Terraform Labs on the real sandbox account, with the Lab role and `.env` as the app uses them, as a fresh `selftest-<random>` AttemptId. After the Solution passes, it runs `teardown.sh` and fails the Lab if anything tagged with that AttemptId is left. Without the `.env` settings, or with an expired sign-in, Terraform Labs are skipped, not failed.

Run the dev server with the Compose `app` stopped (`docker compose stop app`), since both use port 3300.
