# aws-emulator in Docker

Runs [aws/aws-emulator](https://github.com/aws/aws-emulator), a local emulator of the AWS APIs, with Docker Compose. The image is built from source on a distroless base (`gcr.io/distroless/cc-debian12:nonroot`: no shell, no package manager, non-root user) and is published for `linux/amd64` and `linux/arm64`.

## Run locally

```sh
scripts/up.sh                    # builds from source; the first build takes a long time
```

`scripts/up.sh` checks the Docker Engine version and refuses to start on versions older than 28.0.0 (see the note below), then runs `docker compose up --build`. Extra arguments replace `--build`.

To use a published image instead of building:

```sh
AWS_EMULATOR_IMAGE=ghcr.io/<owner>/<repo>:latest scripts/up.sh --no-build
```

To build a specific emulator release: `EMULATOR_REF=v1.0.1046 scripts/up.sh`.

The emulator serves HTTPS with a self-signed certificate on `https://127.0.0.1:9297`. Health check: `GET /__admin/health`.

> **Docker Engine 28.0.0 or newer is required** (enforced by `scripts/up.sh`) for the loopback-only port binding to hold. On older engines a `127.0.0.1` published port can be reachable from other hosts on the same layer-2 network. If you must use an older engine, block inbound access to port 9297 with a host firewall rule (for example in the `DOCKER-USER` iptables chain), then start with `AWS_EMULATOR_ALLOW_OLD_DOCKER=1 scripts/up.sh`. Running `docker compose` directly skips this check.

```sh
curl -k https://127.0.0.1:9297/__admin/health

export AWS_ENDPOINT_URL=https://127.0.0.1:9297
export AWS_CA_BUNDLE=/path/to/ca.pem   # or use --no-verify-ssl with the AWS CLI
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test AWS_REGION=us-east-1
aws s3 ls --no-verify-ssl
```

See the [emulator README](https://github.com/aws/aws-emulator#readme) for how to point SDKs at it.

Notes:

- `docker-compose.yml` passes `--telemetry off`. The emulator sends usage telemetry by default. Remove the `command` line to enable it.
- The container binds `0.0.0.0` (required inside a container), but the port is published on host loopback only. Change the `ports` mapping to expose it further.
- The image has no `HEALTHCHECK` because distroless contains no curl or shell.
- The emulator is for development and testing only, not production or security testing.

## Monthly release

`.github/workflows/release.yml` runs at 03:00 UTC on the 1st of each month and on manual dispatch (optional `emulator_ref` input to build a particular tag or branch). It:

1. Resolves the latest `aws/aws-emulator` release tag.
2. Builds the image on a native `ubuntu-24.04` (amd64) runner and a native `ubuntu-24.04-arm` (arm64) runner, pushing each by digest.
3. Merges both into one multi-arch manifest on GHCR and tags it `latest`, the emulator tag (for example `v1.0.1046`) and the month (`YYYY.MM`).
4. Creates a GitHub release named `YYYY.MM-<emulator tag>`.

Native arm64 runners are used instead of QEMU because compiling the emulator (one crate per AWS service) under emulation would take many hours. Requirements: GitHub-hosted arm64 runners (free for public repos) and `packages: write` for `GITHUB_TOKEN`. After the first run, set the GHCR package visibility to public if you want anonymous pulls.

Caveat: the upstream README asks for very large disk for debug builds. The workflow uses a lean release profile (no debuginfo or LTO) and frees runner disk, but the first run is unverified and may need tuning.

## License

The emulator is CC0-1.0 (vendor/ is Apache-2.0). See its repository.
