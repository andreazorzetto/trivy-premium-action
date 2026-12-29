# CLAUDE.md

Guidance for AI coding agents, and for humans, working in this repository.

## What this is

A composite GitHub Action that scans a container image with the Aqua scanner
image (Trivy Premium) against Aqua SaaS or a self-hosted Aqua server. There is no build step: `action.yaml`
and `entrypoint.sh` are the product, and users consume them straight from a git
ref.

## Layout

| Path | Purpose |
| --- | --- |
| `action.yaml` | Inputs, registry login, call to `entrypoint.sh`, logout, optional SARIF upload |
| `entrypoint.sh` | Validates inputs, then builds and runs the `docker run ... scan` command |
| `test/entrypoint.bats` | Unit tests. They run against the stub in `test/bin/docker` |
| `test/fixtures/app` | Image built and scanned by the end-to-end job |
| `test-manual.sh` | Interactive local smoke test against a real tenant |
| `scripts/release-notes.sh` | Prints the `CHANGELOG.md` section for a version |
| `examples/workflow.yml` | Example consumer workflow. CI does not run it |
| `.github/workflows/ci.yaml` | Lint, unit tests and the end-to-end job |
| `.github/workflows/release.yaml` | Release on a `vX.Y.Z` tag |

## How an input reaches the scanner

An `action.yaml` input becomes an environment variable on the "Run Aqua
Scanner" step, and `entrypoint.sh` turns it into a scanner flag.

| Input | Env var | Scanner flag |
| --- | --- | --- |
| `aqua-server` | `AQUA_SERVER` | `-H` |
| `aqua-token` | `AQUA_TOKEN` | `-A` (Aqua SaaS) |
| `aqua-username`, `aqua-password` | `AQUA_USERNAME`, `AQUA_PASSWORD` | `-U`, `-P` (self-hosted, instead of `-A`) |
| `scanner-version` | `SCANNER_VERSION` | image tag |
| `scanner-image` | `SCANNER_IMAGE` | whole image reference |
| `scan-local` | `SCAN_LOCAL` | `--local` directly before the image, and the Docker socket mount |
| `image-registry-integration` | `IMAGE_REGISTRY_INTEGRATION` | `--registry` |
| `register-compliant` | `REGISTER_COMPLIANT` | `--register-compliant` |
| `format`, `output` | `INPUT_FORMAT`, `INPUT_OUTPUT` | `--jsonfile`, `--sarif --sariffile`, `--html --htmlfile` |
| `scanner-args` | `SCANNER_ARGS` | appended as given |
| `scan-ref` | `INPUT_SCAN_REF` | positional image reference |

Adding or changing an input touches five places: the input and its env mapping
in `action.yaml`, the flag in `entrypoint.sh`, a unit test, the inputs table in
`README.md`, and `CHANGELOG.md`.

## Commands

```bash
make lint   # shellcheck and actionlint
make test   # bats unit tests: no credentials, network or Docker daemon needed
```

CI also runs `zizmor` on the workflows and the action.

To see the command the script would run without touching Docker:

```bash
export DOCKER_STUB_LOG=/tmp/docker-args
PATH="$PWD/test/bin:$PATH" GITHUB_WORKSPACE="$PWD" \
  AQUA_SERVER=https://example.test AQUA_TOKEN=x \
  INPUT_SCAN_REF=my-app:1 INPUT_FORMAT=sarif ./entrypoint.sh
cat "$DOCKER_STUB_LOG"
```

## Tests

- **Unit** (`test/entrypoint.bats`): every input combination is asserted on the
  recorded docker arguments. Add a test with every behaviour change. These run
  on pull requests, including from forks.
- **End-to-end** (the `e2e` job in `ci.yaml`): runs the action with `uses: ./`
  against a live tenant, once on a locally built image and once through a
  registry integration. It needs the `AQUA_REGISTRY_USERNAME`,
  `AQUA_REGISTRY_PASSWORD`, `AQUA_TOKEN` and optionally `AQUA_SERVER` secrets.
  It never runs on pull requests. Without secrets it is skipped with a warning
  on `master` and fails on a release tag.
- The registry scan defaults to `alpine:3.20` through an integration named
  `Docker Hub`. Override with the repository variables `E2E_REGISTRY_IMAGE` and
  `E2E_REGISTRY_INTEGRATION`.

## Rules

- Never put `${{ inputs.* }}` or `${{ secrets.* }}` inside a `run:` script.
  Map them to `env:` and use shell variables.
- Never print the assembled docker command. It contains the scanner token or
  password.
- Build the command as a bash array and quote every expansion.
- Validate inputs before the first docker call, and fail with `die`.
- Reference third-party actions by full commit SHA with the version in a
  comment. Dependabot keeps them current.
- Never commit real scan output. It carries details of the tenant that
  produced it. Use synthetic fixtures.
- Mount the Docker socket into the scanner container only when the scan mode
  needs it.
- Keep `README.md` and `CHANGELOG.md` in sync with `action.yaml`.

## Releasing

1. Add a `## [X.Y.Z] - YYYY-MM-DD` section to `CHANGELOG.md` and merge it to
   `master`.
2. Tag that commit `vX.Y.Z` and push the tag.
3. `release.yaml` checks the tag is on `master`, runs lint, unit and
   end-to-end tests, creates the GitHub release from the changelog section,
   and moves the major tag (`vX`).

Never move or delete a published `vX.Y.Z` tag. A breaking change to inputs or
defaults needs a new major version.

## Limits

- Container images only.
- Aqua SaaS with a scanner token, or self-hosted Aqua with a username and
  password. The self-hosted mode has unit tests and was verified by hand; the
  end-to-end job runs against Aqua SaaS only.
- Linux runners with Docker.
- SARIF upload needs `security-events: write` on the calling job and code
  scanning available on the repository.
