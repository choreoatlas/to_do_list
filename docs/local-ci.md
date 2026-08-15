# Local macOS CI

## Architecture and current migration state

GitHub Actions schedules and reports the job. A repository-scoped macOS
self-hosted runner checks out this repository, then `make ci` builds and runs a
Linux Node.js 20 container. The container performs TypeScript type checking,
all Vitest API/SQLite tests, and a production TypeScript build.

The workflow does not use `jobs.<job>.container`, which is not supported on a
macOS runner. `node:20-bookworm-slim` publishes both `linux/arm64` and
`linux/amd64`, so Apple Silicon does not require slow amd64 emulation.

`.github/workflows/ci.yml` remains unchanged as the GitHub-hosted fallback. The
new `.github/workflows/ci-local.yml` is initially manual-only and therefore
cannot run untrusted fork code automatically.

## Prerequisites

- Prefer a dedicated, non-administrator macOS user.
- Docker Desktop with Compose V2 and Buildx must be available in that user's
  graphical login session. Suggested allocation: 6-8 CPUs, 12-16GB memory,
  2-4GB swap, and an 80-120GB disk limit.
- Maintain at least 20GB free disk space.
- Register a repository-scoped runner with labels `self-hosted`, `macOS`,
  `local-ci`, and optionally `docker`. The workflow requires the first three.

## Register and operate the runner

Open **GitHub repository → Settings → Actions → Runners → New self-hosted
runner**, then select macOS and the architecture reported by `uname -m`. Run
GitHub's current download commands and register using its short-lived token.
Never save that token in this repository.

```bash
cd "$HOME/actions-runner"
./config.sh \
  --url "https://github.com/choreoatlas/to_do_list" \
  --token "TOKEN_FROM_GITHUB" \
  --name "mac-local-ci-01" \
  --labels "local-ci,docker" \
  --work "_work" \
  --unattended
```

Test in the foreground first:

```bash
cd "$HOME/actions-runner"
./run.sh
```

After a successful manual job, stop the foreground process and install the
user service:

```bash
cd "$HOME/actions-runner"
./svc.sh install
./svc.sh start
./svc.sh status
./svc.sh stop
```

Docker Desktop must run in the same CI user's login session. A runner service
can appear online while Docker is unavailable after reboot; `preflight.sh`
waits up to 120 seconds and then fails without exposing environment variables.

## Run and trigger CI

From the repository root:

```bash
./scripts/ci/preflight.sh
make ci
LOCAL_CI_RUN_ID=ci-local-manual ./scripts/ci/cleanup.sh
```

The test container has no network, uses a read-only root filesystem with small
temporary filesystems only for Vitest cache and build output, and does not mount
the host home directory or Docker socket. To trigger it through GitHub, open
**Actions → CI Local → Run workflow**. Confirm checkout succeeds,
typecheck/tests/build pass, Cleanup runs, and the runner returns to Idle.

## Security and later automatic triggers

Never execute public fork PR code on this runner and never use
`pull_request_target` to check out and run PR code. After several successful
manual and reboot tests, `push` can be enabled for trusted branches. A
same-repository PR trigger must include this job condition:

```yaml
if: >
  github.event_name != 'pull_request' ||
  github.event.pull_request.head.repo.full_name == github.repository
```

Use the existing GitHub-hosted workflow for external fork PRs. Keep workflow
permissions minimal and keep production credentials and personal files off the
CI account.

## Diagnostics, disk cleanup, pause, and removal

Runner diagnostics are in `$HOME/actions-runner/_diag`. Inspect disk use with:

```bash
docker system df
df -h
```

Occasional, deliberate cleanup can retain recent cache:

```bash
docker container prune -f
docker image prune -f --filter "until=168h"
docker builder prune -f --filter "until=168h"
```

Do not routinely run `docker system prune -a --volumes`. Pause and resume the
runner with `./svc.sh stop` and `./svc.sh start`. To remove it, stop it, run
`./svc.sh uninstall`, then run `./config.sh remove --token TOKEN_FROM_GITHUB`
with a fresh removal token from GitHub's runner page.

## Rollback

Stop the local runner, remove `Local Docker CI` from required checks, and keep
or re-enable `.github/workflows/ci.yml`. Do not retire the GitHub-hosted check
until the local workflow has remained stable under manual, push, and trusted-PR
runs for several days.
