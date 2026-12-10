#!/usr/bin/env bash
# Use the documented Docker interface instead of the upstream composite wrapper.
# https://github.com/lowlighter/metrics/blob/v3.34/.github/readme/partials/documentation/setup/docker.md
set -euo pipefail

: "${INPUT_TOKEN:?Set INPUT_TOKEN to a GitHub personal access token}"

# v3.34-beta, the prebuilt image used by lowlighter/metrics@v3.34.
# Pin the digest so scheduled runs do not silently change the renderer.
image=ghcr.io/lowlighter/metrics@sha256:b8013996b12be3ea049fad2e18db6b31083575a197e43ed63a690a094b9164fb

# Registry failures should retry, never fall back to the broken upstream build.
for attempt in 1 2 3; do
  if docker pull "$image"; then
    break
  else
    status=$?
    if (( attempt == 3 )); then
      printf 'Metrics image pull failed after 3 attempts\n' >&2
      exit "$status"
    fi
    sleep "$((attempt * 5))"
  fi
done

renders=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/metrics.XXXXXXXX")
trap 'rm -rf -- "$renders"' EXIT

# Pass variable names, never token values on the command line or in an env file.
env_args=()
while IFS= read -r input; do
  env_args+=(--env "$input")
done < <(compgen -e INPUT_)

# Output stays local; git-auto-commit-action owns publishing and serialization.
docker run --init --rm --volume "$renders:/renders" \
  "${env_args[@]}" \
  --env INPUT_OUTPUT_ACTION=none \
  --env INPUT_FILENAME=github-metrics.svg \
  "$image"
test -s "$renders/github-metrics.svg"
cp "$renders/github-metrics.svg" "${1:-github-metrics.svg}"
