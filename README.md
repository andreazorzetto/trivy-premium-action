# Aqua Security Scanner (Trivy Premium) Action

[![CI](https://github.com/andreazorzetto/trivy-premium-action/actions/workflows/ci.yaml/badge.svg?branch=master)](https://github.com/andreazorzetto/trivy-premium-action/actions/workflows/ci.yaml)
[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE)

A [GitHub Action](https://github.com/features/actions) that scans container
images with the [Aqua Security](https://www.aquasec.com/) scanner (Trivy
Premium) and reports the results to Aqua SaaS or to a self-hosted Aqua server.

> **Status:** maintained by an Aqua Security solution architect. It is not an
> officially supported Aqua product. Use [issues](../../issues) for bugs and
> requests.

## Contents

* [What it does](#what-it-does)
* [Quick start](#quick-start)
* [Requirements](#requirements)
* [Inputs](#inputs)
* [Outputs](#outputs)
* [Examples](#examples)
* [Security](#security)
* [Versioning](#versioning)
* [Development](#development)

## What it does

1. Logs in to `registry.aquasec.com` and pulls the scanner image.
2. Scans one container image, either from the local Docker daemon or through a
   registry integration configured in Aqua.
3. Sends the result to your Aqua tenant or server, where Image Assurance Policies
   are evaluated. The step fails when the scanner reports a failure, for
   example a non-compliant image.
4. Prints the text report in the job log and optionally writes a JSON, SARIF or
   HTML report.
5. Optionally uploads the SARIF report to GitHub code scanning.
6. Logs out of the registry.

## Quick start

```yaml
- name: Build image
  run: docker build -t my-app:${{ github.sha }} .

- name: Scan with Aqua Security
  uses: andreazorzetto/trivy-premium-action@v2
  with:
    aqua-registry-username: ${{ secrets.AQUA_REGISTRY_USERNAME }}
    aqua-registry-password: ${{ secrets.AQUA_REGISTRY_PASSWORD }}
    aqua-server: ${{ secrets.AQUA_SERVER }}
    aqua-token: ${{ secrets.AQUA_TOKEN }}
    scan-ref: my-app:${{ github.sha }}
```

## Requirements

* A Linux runner with Docker (`ubuntu-latest` works).
* An Aqua SaaS tenant and a scanner token, or a self-hosted Aqua server and a
  user with the Scanner role (see [Self-hosted Aqua](#self-hosted-aqua)).
* Credentials for `registry.aquasec.com`.

Store the credentials as repository or organisation secrets:

| Secret | Description | Example |
|--------|-------------|---------|
| `AQUA_REGISTRY_USERNAME` | Aqua registry username | `user@company.com` |
| `AQUA_REGISTRY_PASSWORD` | Aqua registry password | |
| `AQUA_SERVER` | Aqua SaaS platform URL for your region | `https://eu-1.console.cloud.aquasec.com` |
| `AQUA_TOKEN` | Scanner token from the Aqua Console | |

`AQUA_SERVER` depends on how scanners are set up in your tenant. Take the URL
and the token from the scanner deployment command in the Aqua Console.

* **Scanner Groups enabled:** use the regional URL from the table below, with
  the token of a CI/CD scanner group (Administration > Scanner Groups).
* **Scanner Groups not enabled:** use your environment URL,
  `https://<ENVIRONMENT_ID>.cloud.aquasec.com`, with the token of a scanner
  (Administration > Scanners).

Regional endpoints:

| Region | URL |
|--------|-----|
| US (default) | `https://console.cloud.aquasec.com` |
| EMEA | `https://eu-1.console.cloud.aquasec.com` |
| APAC | `https://asia-1.console.cloud.aquasec.com` |
| Australia | `https://ap-2.console.cloud.aquasec.com` |

## Inputs

### Authentication

| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `aqua-registry-username` | Yes | | Username for the scanner registry |
| `aqua-registry-password` | Yes | | Password for the scanner registry |
| `aqua-server` | No | `https://console.cloud.aquasec.com` | Aqua SaaS platform URL, or the URL of a self-hosted Aqua server |
| `aqua-token` | SaaS | | Scanner token for Aqua SaaS |
| `aqua-username` | Self-hosted | | User with the Scanner role. Use with `aqua-password` instead of `aqua-token` |
| `aqua-password` | Self-hosted | | Password of that user |

### Scanner image

| Input | Default | Description |
|-------|---------|-------------|
| `scanner-version` | `latest-saas` | Tag of `registry.aquasec.com/scanner` to run, for example `2510.5.12` |
| `scanner-image` | | Full image reference. Overrides `scanner-version`. Use it to pin by digest or to pull from a mirror |
| `scanner-registry` | `registry.aquasec.com` | Registry to log in to before pulling the scanner image |

### Scan behaviour

| Input | Required | Default | Description |
|-------|----------|---------|-------------|
| `scan-ref` | Yes | | Image to scan, for example `my-app:1.2.3` |
| `scan-local` | No | `true` | Scan an image from the local Docker daemon. Set to `false` to scan through a registry integration |
| `image-registry-integration` | No | | Registry name as configured in Aqua, for example `Docker Hub` |
| `register-compliant` | No | `false` | Register the image in Aqua only if it passes the assurance policies |
| `scanner-args` | No | | Extra arguments for the scanner `scan` command, split on whitespace, for example `--checkonly --show-negligible` |

### Output

| Input | Default | Description |
|-------|---------|-------------|
| `format` | `table` | `table`, `json`, `sarif` or `html`. The text report is always printed in the job log |
| `output` | `aqua-results.<format>` | Report file path. It must be inside the workspace |
| `upload-sarif` | `true` | Upload the SARIF report to GitHub code scanning. Applies only when `format` is `sarif` |
| `sarif-category` | | Code scanning category. Set a distinct value per image when one workflow scans several |

## Outputs

| Output | Description |
|--------|-------------|
| `report` | Absolute path of the report file. Empty when `format` is `table` |

## Examples

A complete working repository is at
[andreazorzetto/trivy-premium-example-actions](https://github.com/andreazorzetto/trivy-premium-example-actions).
It builds an image and scans it with this action, and shows the same scan with
the scanner image and the scanner binary for comparison.

### Register only compliant images

```yaml
- name: Scan and register a compliant image
  uses: andreazorzetto/trivy-premium-action@v2
  with:
    aqua-registry-username: ${{ secrets.AQUA_REGISTRY_USERNAME }}
    aqua-registry-password: ${{ secrets.AQUA_REGISTRY_PASSWORD }}
    aqua-server: ${{ secrets.AQUA_SERVER }}
    aqua-token: ${{ secrets.AQUA_TOKEN }}
    scan-ref: my-app:${{ github.sha }}
    image-registry-integration: Docker Hub
    register-compliant: 'true'
```

### Results in the GitHub Security tab

With `format: sarif` the report is uploaded to code scanning, including when
the scan step fails on a policy. The job needs the `security-events: write`
permission, and code scanning must be available for the repository.

```yaml
jobs:
  scan:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      security-events: write
    steps:
      - uses: actions/checkout@v7
      - run: docker build -t my-app:${{ github.sha }} .
      - uses: andreazorzetto/trivy-premium-action@v2
        with:
          aqua-registry-username: ${{ secrets.AQUA_REGISTRY_USERNAME }}
          aqua-registry-password: ${{ secrets.AQUA_REGISTRY_PASSWORD }}
          aqua-server: ${{ secrets.AQUA_SERVER }}
          aqua-token: ${{ secrets.AQUA_TOKEN }}
          scan-ref: my-app:${{ github.sha }}
          format: sarif
          sarif-category: my-app
```

Set `upload-sarif: 'false'` to keep the file and handle the upload yourself.
The path is available as `steps.<id>.outputs.report`.

The upload uses CodeQL Action v4, which needs GitHub.com or GitHub Enterprise
Server 3.19 or later.

### Scan an image that is already in a registry

```yaml
- uses: andreazorzetto/trivy-premium-action@v2
  with:
    aqua-registry-username: ${{ secrets.AQUA_REGISTRY_USERNAME }}
    aqua-registry-password: ${{ secrets.AQUA_REGISTRY_PASSWORD }}
    aqua-server: ${{ secrets.AQUA_SERVER }}
    aqua-token: ${{ secrets.AQUA_TOKEN }}
    scan-ref: my-org/my-app:1.2.3
    scan-local: 'false'
    image-registry-integration: Docker Hub
```

### Report without failing the pipeline

`--checkonly` makes the scanner return success when the image fails an
assurance policy. Any other scanner flag can be passed the same way.

```yaml
- uses: andreazorzetto/trivy-premium-action@v2
  with:
    aqua-registry-username: ${{ secrets.AQUA_REGISTRY_USERNAME }}
    aqua-registry-password: ${{ secrets.AQUA_REGISTRY_PASSWORD }}
    aqua-server: ${{ secrets.AQUA_SERVER }}
    aqua-token: ${{ secrets.AQUA_TOKEN }}
    scan-ref: my-app:${{ github.sha }}
    scanner-args: --checkonly --layer-vulnerabilities
```

### Self-hosted Aqua

A self-hosted Aqua server authenticates the scanner with a username and
password instead of a token. Use a scanner tag that matches your server
version.

```yaml
- uses: andreazorzetto/trivy-premium-action@v2
  with:
    aqua-registry-username: ${{ secrets.AQUA_REGISTRY_USERNAME }}
    aqua-registry-password: ${{ secrets.AQUA_REGISTRY_PASSWORD }}
    aqua-server: https://aqua.example.com:8080
    aqua-username: ${{ secrets.AQUA_USERNAME }}
    aqua-password: ${{ secrets.AQUA_PASSWORD }}
    scanner-version: '2022.4' # the scanner tag for your server version
    scan-ref: my-app:${{ github.sha }}
```

* The runner must reach the Aqua server, so a server on a private network
  needs a self-hosted runner.
* If the server certificate is not trusted by the scanner image, either add
  `scanner-args: --no-verify` to skip TLS verification, or build a scanner
  image that includes your certificate authority and set `scanner-image`.
* This mode was verified by hand against a self-hosted server with a
  self-signed certificate, using `--no-verify`. The automated end-to-end tests
  of this repository run against Aqua SaaS only.

A complete workflow is in [examples/workflow.yml](examples/workflow.yml).

## Security

This action handles Aqua scanner credentials and registry credentials, so treat
it like any other privileged dependency.

* **Pin the action to a commit.** Tags can be moved; a commit SHA cannot. Take
  the SHA of a release from the [releases page](../../releases):

  ```yaml
  uses: andreazorzetto/trivy-premium-action@<commit-sha> # v2.0.0
  ```

* **Pin the scanner image.** `latest-saas` floats. Set `scanner-version` to a
  fixed version, or `scanner-image` to a digest.
* **Docker socket.** With `scan-local: 'true'` the scanner container is given
  the Docker socket of the runner, which is equivalent to root on that runner.
  It is not mounted when `scan-local` is `false`.
* **Workspace.** The workspace is mounted read-write into the scanner
  container so that it can write the report.
* **Token and password.** The scanner token, or the username and password
  for a self-hosted server, are passed to the scanner as command-line
  arguments and are visible to other processes on the runner while the scan
  runs. Prefer ephemeral runners.
* **Registry credentials** are removed with `docker logout` when the action
  ends, whether the scan passed or failed.

To report a vulnerability, see [SECURITY.md](SECURITY.md).

## Versioning

Releases follow [semantic versioning](https://semver.org/). Each release has
an immutable `vX.Y.Z` tag, and a moving `vX` tag points to the newest release
of that major version. Changes are listed in [CHANGELOG.md](CHANGELOG.md).

## Development

```bash
make lint   # shellcheck and actionlint
make test   # unit tests with bats, no credentials or Docker daemon needed
```

[CLAUDE.md](CLAUDE.md) describes the layout, the working rules and the release
process.

## License

Apache License 2.0. See [LICENSE](LICENSE).
