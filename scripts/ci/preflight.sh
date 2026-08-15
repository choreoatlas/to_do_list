#!/usr/bin/env bash
set -Eeuo pipefail

# launchd services often receive a smaller PATH than interactive shells.
export PATH="/Applications/Docker.app/Contents/Resources/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"

workspace="${GITHUB_WORKSPACE:-$(pwd)}"

echo "=== Local CI preflight ==="
echo "User: $(id -un)"
echo "Host: $(hostname)"
echo "Architecture: $(uname -m)"
echo "macOS: $(sw_vers -productVersion)"
echo "Workspace: ${workspace}"

for command_name in git docker; do
  if ! command -v "${command_name}" >/dev/null 2>&1; then
    echo "::error::Required command not found: ${command_name}"
    exit 1
  fi
done

echo "Waiting for Docker (up to 120 seconds)..."
docker_ready=false
for attempt in $(seq 1 60); do
  if docker info >/dev/null 2>&1; then
    docker_ready=true
    break
  fi
  echo "Docker is not ready; attempt ${attempt}/60"
  sleep 2
done

if [[ "${docker_ready}" != "true" ]]; then
  echo "::error::Docker did not become ready within 120 seconds"
  exit 1
fi

docker version
docker compose version
docker buildx version

echo "=== Disk availability ==="
df -h "${workspace}"
available_kb="$(df -Pk "${workspace}" | awk 'NR==2 {print $4}')"
minimum_kb=$((20 * 1024 * 1024))
if (( available_kb < minimum_kb )); then
  echo "::error::Less than 20GB disk space is available"
  exit 1
fi

echo "Preflight passed."
