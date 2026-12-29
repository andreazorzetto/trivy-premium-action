# Changelog

All notable changes to this project are documented in this file. The format
follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the
project follows [Semantic Versioning](https://semver.org/).

## [2.1.0] - 2026-12-29

### Added

- Self-hosted Aqua: `aqua-username` and `aqua-password` inputs authenticate
  the scanner with a user that has the Scanner role, instead of `aqua-token`.
  Set one method or the other.

## [2.0.0] - 2026-12-29

First release with automated tests and a release pipeline. It replaces the 1.x
preview releases.

### Added

- Scan a container image with the Aqua scanner against Aqua SaaS, either from
  the local Docker daemon (`scan-local`) or through a registry integration
  (`image-registry-integration`).
- `register-compliant` input to register the image only when it passes the
  assurance policies.
- Reports as `table`, `json`, `sarif` or `html` (`format`), written inside the
  workspace (`output`). The text report is always printed to the job log.
- SARIF upload to GitHub code scanning (`upload-sarif`), also when the scan
  fails, so policy failures reach the Security tab. `sarif-category` lets one
  workflow upload results for several images.
- `scanner-version` input, with `latest-saas` as the default tag, and
  `scanner-image` to pin the scanner by digest or pull it from a mirror.
- `scanner-registry` input for the registry to log in to.
- `scanner-args` input to pass extra arguments to the scanner.
- `report` output with the absolute path of the report file.
- Input validation: an unknown `format`, an invalid boolean or an `output`
  path outside the workspace fails the step.
- Unit tests that run without credentials, and an end-to-end test that runs
  the action against a live tenant.
- Release workflow: a `vX.Y.Z` tag runs the tests, publishes the release and
  moves the major tag.

### Security

- Registry credentials reach the login step through environment variables and
  are never expanded into a script.
- The action logs out of the registry when it ends.
- The Docker socket is mounted into the scanner container only when
  `scan-local` is `true`.
- Third-party actions are pinned to commit SHAs.

## [1.x] - withdrawn

Versions 1.0.0 and 1.0.1 were preview releases. They have been withdrawn and
the `v1` tags no longer exist. Use `v2`.

[2.1.0]: https://github.com/andreazorzetto/trivy-premium-action/releases/tag/v2.1.0
[2.0.0]: https://github.com/andreazorzetto/trivy-premium-action/releases/tag/v2.0.0
