#!/usr/bin/env bash
# Builds and runs the Aqua scanner container for a single image scan.
# All configuration arrives through environment variables set by action.yaml.
set -euo pipefail

die() {
  echo "::error title=Aqua scanner::$*" >&2
  exit 2
}

# Normalises a boolean input. Usage: to_bool <input-name> <value>
to_bool() {
  case "$2" in
    true | True | TRUE) echo true ;;
    false | False | FALSE | '') echo false ;;
    *) die "Input '$1' must be 'true' or 'false', got '$2'" ;;
  esac
}

# Resolves a report path to an absolute path inside the workspace.
# Usage: resolve_report <path-or-empty> <default-file-name>
resolve_report() {
  local path="${1:-$2}"
  [[ "$path" == /* ]] || path="${workspace}/${path}"
  case "/${path}/" in
    */../* | */./*) die "Input 'output' must not contain '.' or '..' segments: ${1}" ;;
  esac
  [[ "$path" == "${workspace}/"* ]] ||
    die "Input 'output' must be inside the workspace (${workspace}): ${1}"
  mkdir -p "$(dirname "$path")"
  printf '%s' "$path"
}

################################################################################
# Validate inputs
################################################################################

[ -n "${AQUA_SERVER:-}" ] || die "Input 'aqua-server' is required"
[ -n "${AQUA_TOKEN:-}" ] || die "Input 'aqua-token' is required"
[ -n "${GITHUB_WORKSPACE:-}" ] || die "GITHUB_WORKSPACE is not set"
workspace="${GITHUB_WORKSPACE%/}"

scan_ref="${INPUT_SCAN_REF:-}"
[ -n "$scan_ref" ] || die "Input 'scan-ref' is required"
[[ "$scan_ref" != -* ]] || die "Input 'scan-ref' must be an image reference, got '${scan_ref}'"

scanner_image="${SCANNER_IMAGE:-}"
if [ -z "$scanner_image" ]; then
  scanner_image="registry.aquasec.com/scanner:${SCANNER_VERSION:-latest-saas}"
fi
[[ "$scanner_image" =~ ^[A-Za-z0-9][A-Za-z0-9._/:@-]*$ ]] ||
  die "Scanner image reference is not valid: '${scanner_image}'"

scan_local="$(to_bool scan-local "${SCAN_LOCAL:-true}")"
register_compliant="$(to_bool register-compliant "${REGISTER_COMPLIANT:-false}")"

format="${INPUT_FORMAT:-table}"
case "$format" in
  table | json | sarif | html) ;;
  *) die "Input 'format' must be one of table, json, sarif, html, got '${format}'" ;;
esac

report=""
if [ "$format" != "table" ]; then
  report="$(resolve_report "${INPUT_OUTPUT:-}" "aqua-results.${format}")"
elif [ -n "${INPUT_OUTPUT:-}" ]; then
  echo "::warning title=Aqua scanner::Input 'output' is ignored when format is 'table'"
fi

extra_args=()
if [ -n "${SCANNER_ARGS:-}" ]; then
  read -ra extra_args <<<"${SCANNER_ARGS}"
fi

################################################################################
# Build the docker command
################################################################################

docker_cmd=(docker run --rm)

# The Docker socket gives the scanner container control of the Docker daemon.
# It is needed only to read a locally built image, so mount it only then.
if [ "$scan_local" = "true" ]; then
  docker_cmd+=(-v "${DOCKER_SOCKET:-/var/run/docker.sock}:/var/run/docker.sock")
fi

# The workspace is mounted at the same path so report paths match on both sides.
docker_cmd+=(-v "${workspace}:${workspace}" -w "${workspace}")

docker_cmd+=("${scanner_image}" scan)
docker_cmd+=(-H "${AQUA_SERVER}" -A "${AQUA_TOKEN}")

if [ -n "${IMAGE_REGISTRY_INTEGRATION:-}" ]; then
  docker_cmd+=(--registry "${IMAGE_REGISTRY_INTEGRATION}")
fi
if [ "$register_compliant" = "true" ]; then
  docker_cmd+=(--register-compliant)
fi

# Always print the text report so results are visible in the job log.
docker_cmd+=(--text)

case "$format" in
  json) docker_cmd+=(--jsonfile "${report}") ;;
  sarif) docker_cmd+=(--sarif --sariffile "${report}") ;;
  html) docker_cmd+=(--html --htmlfile "${report}") ;;
esac

if [ "${#extra_args[@]}" -gt 0 ]; then
  docker_cmd+=("${extra_args[@]}")
fi

# The scanner documents --local as taking the image name, so the flag goes
# directly in front of the scan target.
if [ "$scan_local" = "true" ]; then
  docker_cmd+=(--local)
fi
docker_cmd+=("${scan_ref}")

################################################################################
# Run
################################################################################

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  echo "report=${report}" >>"${GITHUB_OUTPUT}"
fi

echo "Scanner image: ${scanner_image}"
echo "Scan target:   ${scan_ref} (local: ${scan_local})"
if [ -n "$report" ]; then
  echo "Report file:   ${report}"
fi
echo "Running Aqua Scanner..."

# The command line is never printed: it contains the scanner token.
exec "${docker_cmd[@]}"
