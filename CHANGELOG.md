# Changelog

All notable changes to this project are documented in this file. The format
follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the
project follows [Semantic Versioning](https://semver.org/).

## [2.0.0] - 2026-12-29

First release with automated tests and a release pipeline. It replaces the 1.x
preview releases, which are withdrawn.

### Added

- `scanner-image` input to pin the scanner by digest or pull it from a mirror.
- `scanner-registry` input for the registry to log in to.
- `scanner-args` input to pass extra arguments to the scanner.
- `sarif-category` input, so one workflow can upload results for several images.
- `report` output with the absolute path of the report file.
- Unit tests that run without credentials, and an end-to-end test that runs
  the action against a live tenant.
- Release workflow: a `vX.Y.Z` tag runs the tests, publishes the release and
  moves the major tag.

### Changed

- The default scanner tag is `latest-saas`, the tag the Aqua documentation
  uses. It was `saas-latest`.
- `scan-ref` is now required. It used to default to `.`, which is not an image.
- `format` and the boolean inputs are validated. Unknown values fail the step.
- `format: json` writes `aqua-results.json` by default. It used to print JSON
  to the job log, mixed with the text report.
- `format: html` writes `aqua-results.html` by default.
- `output` must be a path inside the workspace.
- The SARIF upload also runs when the scan step fails, so policy failures
  reach the Security tab.
- The SARIF upload uses CodeQL Action v4.
- The Docker socket is mounted into the scanner container only when
  `scan-local` is `true`.
- The action no longer adds its directory to `PATH` or sets `SARIF_FILE` in the
  job environment.

### Security

- Registry credentials are passed to the login step through environment
  variables and are no longer expanded into the script.
- The action logs out of the registry when it ends.
- Third-party actions are pinned to commit SHAs.

[2.0.0]: https://github.com/andreazorzetto/trivy-premium-action/releases/tag/v2.0.0
