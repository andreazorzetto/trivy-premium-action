#!/usr/bin/env bats
# Unit tests for entrypoint.sh. They run against a stub docker (test/bin/docker)
# and need no credentials, no network and no Docker daemon.

setup() {
  REPO_ROOT="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
  export GITHUB_WORKSPACE="${BATS_TEST_TMPDIR}/workspace"
  export GITHUB_OUTPUT="${BATS_TEST_TMPDIR}/github_output"
  export DOCKER_STUB_LOG="${BATS_TEST_TMPDIR}/docker_args"
  mkdir -p "${GITHUB_WORKSPACE}"
  : >"${GITHUB_OUTPUT}"
  export PATH="${REPO_ROOT}/test/bin:${PATH}"

  # Minimum valid configuration
  export AQUA_SERVER="https://aqua.example.test"
  export AQUA_TOKEN="unit-test-token"
  export INPUT_SCAN_REF="my-app:1.2.3"
  unset AQUA_USERNAME AQUA_PASSWORD SCANNER_VERSION SCANNER_IMAGE SCANNER_ARGS IMAGE_REGISTRY_INTEGRATION \
    REGISTER_COMPLIANT SCAN_LOCAL INPUT_FORMAT INPUT_OUTPUT DOCKER_SOCKET DOCKER_STUB_EXIT
}

# The recorded docker arguments, space separated on one line.
docker_args() {
  tr '\n' ' ' <"${DOCKER_STUB_LOG}"
}

# Succeeds when the recorded arguments contain the given argument exactly.
has_arg() {
  grep -Fxq -- "$1" "${DOCKER_STUB_LOG}"
}

# Succeeds when the recorded arguments do not contain the given argument.
lacks_arg() {
  ! grep -Fxq -- "$1" "${DOCKER_STUB_LOG}"
}

# Succeeds when the given text appears nowhere in the recorded arguments.
lacks_text() {
  ! grep -Fq -- "$1" "${DOCKER_STUB_LOG}"
}

@test "defaults: local scan of the image with the text report" {
  run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  [[ "$(docker_args)" == "run --rm -v /var/run/docker.sock:/var/run/docker.sock -v ${GITHUB_WORKSPACE}:${GITHUB_WORKSPACE} -w ${GITHUB_WORKSPACE} registry.aquasec.com/scanner:latest-saas scan -H https://aqua.example.test -A unit-test-token --text --local my-app:1.2.3 " ]]
}

@test "the scanner token never appears in the job log" {
  run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  [[ "$output" != *"unit-test-token"* ]]
}

@test "scan-local=false drops --local and does not mount the Docker socket" {
  SCAN_LOCAL=false run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  lacks_arg "--local"
  lacks_text "docker.sock"
}

@test "registry integration and register-compliant are passed through" {
  IMAGE_REGISTRY_INTEGRATION="Docker Hub" REGISTER_COMPLIANT=true run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  has_arg "--registry"
  has_arg "Docker Hub"
  has_arg "--register-compliant"
}

@test "a registry scan passes the image as the last argument, without --local" {
  SCAN_LOCAL=false IMAGE_REGISTRY_INTEGRATION="Docker Hub" run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  [[ "$(docker_args)" == *"--registry Docker Hub --text my-app:1.2.3 " ]]
}

@test "scanner-version selects the image tag" {
  SCANNER_VERSION=2510.5.12 run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  has_arg "registry.aquasec.com/scanner:2510.5.12"
}

@test "scanner-image overrides scanner-version and accepts a digest" {
  SCANNER_VERSION=ignored SCANNER_IMAGE="mirror.example.test/aqua/scanner@sha256:0123456789abcdef" \
    run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  has_arg "mirror.example.test/aqua/scanner@sha256:0123456789abcdef"
  lacks_text "ignored"
}

@test "an invalid scanner image reference is rejected" {
  SCANNER_IMAGE="scanner --privileged" run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 2 ]
  [ ! -e "${DOCKER_STUB_LOG}" ]
}

@test "format=sarif defaults the report to aqua-results.sarif in the workspace" {
  INPUT_FORMAT=sarif run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  has_arg "--sarif"
  has_arg "--sariffile"
  has_arg "${GITHUB_WORKSPACE}/aqua-results.sarif"
  grep -Fxq "report=${GITHUB_WORKSPACE}/aqua-results.sarif" "${GITHUB_OUTPUT}"
}

@test "format=json writes to a file, not to stdout" {
  INPUT_FORMAT=json run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  has_arg "--jsonfile"
  has_arg "${GITHUB_WORKSPACE}/aqua-results.json"
  lacks_text "/dev/stdout"
}

@test "format=html passes --html and --htmlfile" {
  INPUT_FORMAT=html INPUT_OUTPUT=report.html run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  has_arg "--html"
  has_arg "--htmlfile"
  has_arg "${GITHUB_WORKSPACE}/report.html"
}

@test "a relative output path in a sub-directory is created and resolved" {
  INPUT_FORMAT=json INPUT_OUTPUT=reports/scan/result.json run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  [ -d "${GITHUB_WORKSPACE}/reports/scan" ]
  has_arg "${GITHUB_WORKSPACE}/reports/scan/result.json"
}

@test "an absolute output path inside the workspace adds no extra mount" {
  INPUT_FORMAT=json INPUT_OUTPUT="${GITHUB_WORKSPACE}/result.json" run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  has_arg "${GITHUB_WORKSPACE}/result.json"
  [ "$(grep -Fxc -- "-v" "${DOCKER_STUB_LOG}")" -eq 2 ]
}

@test "an output path outside the workspace is rejected" {
  INPUT_FORMAT=json INPUT_OUTPUT=/tmp/elsewhere/result.json run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 2 ]
  [[ "$output" == *"inside the workspace"* ]]
  [ ! -e "${DOCKER_STUB_LOG}" ]
}

@test "an output path that climbs out of the workspace is rejected" {
  INPUT_FORMAT=json INPUT_OUTPUT=../result.json run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 2 ]
  [ ! -e "${DOCKER_STUB_LOG}" ]
}

@test "format=table ignores output and reports an empty report path" {
  INPUT_OUTPUT=ignored.txt run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  [[ "$output" == *"ignored when format is 'table'"* ]]
  grep -Fxq "report=" "${GITHUB_OUTPUT}"
}

@test "an unknown format is rejected" {
  INPUT_FORMAT=cyclonedx run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 2 ]
  [[ "$output" == *"must be one of table, json, sarif, html"* ]]
  [ ! -e "${DOCKER_STUB_LOG}" ]
}

@test "a non-boolean scan-local is rejected" {
  SCAN_LOCAL=yes run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 2 ]
  [ ! -e "${DOCKER_STUB_LOG}" ]
}

@test "booleans are accepted in title case" {
  SCAN_LOCAL=False REGISTER_COMPLIANT=True run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  lacks_arg "--local"
  has_arg "--register-compliant"
}

@test "a missing scan-ref is rejected" {
  INPUT_SCAN_REF="" run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 2 ]
  [[ "$output" == *"'scan-ref' is required"* ]]
}

@test "a scan-ref that looks like an option is rejected" {
  INPUT_SCAN_REF="--checkonly" run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 2 ]
  [ ! -e "${DOCKER_STUB_LOG}" ]
}

@test "a missing token is rejected" {
  AQUA_TOKEN="" run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 2 ]
  [[ "$output" == *"Set 'aqua-token'"* ]]
}

@test "scanner-args are appended before the scan target" {
  SCANNER_ARGS="--checkonly --show-negligible" run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  [[ "$(docker_args)" == *"--text --checkonly --show-negligible --local my-app:1.2.3 " ]]
}

@test "the scanner exit code is returned unchanged" {
  DOCKER_STUB_EXIT=4 run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 4 ]
}

@test "shell metacharacters in inputs reach the scanner as literal arguments" {
  IMAGE_REGISTRY_INTEGRATION='My "Registry" $(id) `id`' run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  has_arg 'My "Registry" $(id) `id`'
}

@test "self-hosted: username and password replace the token" {
  AQUA_TOKEN="" AQUA_USERNAME="scanner" AQUA_PASSWORD='p@ss w0rd' run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  [[ "$(docker_args)" == *" scan -H https://aqua.example.test -U scanner -P p@ss w0rd --text "* ]]
  has_arg 'p@ss w0rd'
  lacks_arg "-A"
}

@test "self-hosted: a token together with a username is rejected" {
  AQUA_USERNAME="scanner" AQUA_PASSWORD="secret" run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 2 ]
  [[ "$output" == *"not both"* ]]
  [ ! -s "${DOCKER_STUB_LOG}" ]
}

@test "self-hosted: a username without a password is rejected" {
  AQUA_TOKEN="" AQUA_USERNAME="scanner" run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 2 ]
  [[ "$output" == *"must be set together"* ]]
  [ ! -s "${DOCKER_STUB_LOG}" ]
}

@test "self-hosted: the password is never printed" {
  AQUA_TOKEN="" AQUA_USERNAME="scanner" AQUA_PASSWORD="hunter2-secret" run "${REPO_ROOT}/entrypoint.sh"
  [ "$status" -eq 0 ]
  [[ "$output" != *"hunter2-secret"* ]]
}
